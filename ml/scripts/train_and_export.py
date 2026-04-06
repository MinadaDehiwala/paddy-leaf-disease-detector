#!/usr/bin/env python3
from __future__ import annotations

import argparse
import hashlib
import json
import random
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Sequence, Tuple

import numpy as np
import tensorflow as tf
from sklearn.metrics import classification_report, confusion_matrix
from sklearn.model_selection import train_test_split


SEED = 42


@dataclass
class SplitData:
    train_files: List[Path]
    train_labels: List[int]
    val_files: List[Path]
    val_labels: List[int]
    test_files: List[Path]
    test_labels: List[int]
    class_names: List[str]


@dataclass
class TrainConfig:
    profile: str
    backbone: str
    image_size: int
    batch_size: int
    head_epochs: int
    fine_tune_epochs: int
    head_lr: float
    fine_tune_lr: float
    dropout: float
    augmentation: str
    quantization: str
    class_weights: bool
    fine_tune_fraction: float


PROFILE_DEFAULTS: Dict[str, TrainConfig] = {
    "baseline": TrainConfig(
        profile="baseline",
        backbone="mobilenet_v3_small",
        image_size=224,
        batch_size=32,
        head_epochs=15,
        fine_tune_epochs=0,
        head_lr=1e-3,
        fine_tune_lr=1e-4,
        dropout=0.2,
        augmentation="medium",
        quantization="dynamic",
        class_weights=False,
        fine_tune_fraction=0.0,
    ),
    "fast": TrainConfig(
        profile="fast",
        backbone="mobilenet_v3_small",
        image_size=224,
        batch_size=32,
        head_epochs=10,
        fine_tune_epochs=0,
        head_lr=1e-3,
        fine_tune_lr=1e-4,
        dropout=0.2,
        augmentation="medium",
        quantization="dynamic",
        class_weights=False,
        fine_tune_fraction=0.0,
    ),
    "accurate": TrainConfig(
        profile="accurate",
        backbone="mobilenet_v3_large",
        image_size=224,
        batch_size=24,
        head_epochs=12,
        fine_tune_epochs=8,
        head_lr=8e-4,
        fine_tune_lr=8e-5,
        dropout=0.25,
        augmentation="high",
        quantization="float16",
        class_weights=True,
        fine_tune_fraction=0.35,
    ),
}


def set_seed(seed: int = SEED) -> None:
    random.seed(seed)
    np.random.seed(seed)
    tf.random.set_seed(seed)


def discover_dataset(dataset_dir: Path) -> Tuple[List[Path], List[int], List[str]]:
    if not dataset_dir.exists():
        raise FileNotFoundError(f"Dataset directory not found: {dataset_dir}")

    class_dirs = sorted([d for d in dataset_dir.iterdir() if d.is_dir()])
    if not class_dirs:
        raise RuntimeError(f"No class directories found in {dataset_dir}")

    class_names = [d.name for d in class_dirs]
    file_paths: List[Path] = []
    labels: List[int] = []

    valid_suffixes = {".jpg", ".jpeg", ".png", ".bmp", ".webp"}
    for idx, class_dir in enumerate(class_dirs):
        for img in sorted(class_dir.rglob("*")):
            if img.is_file() and img.suffix.lower() in valid_suffixes:
                file_paths.append(img)
                labels.append(idx)

    if len(file_paths) < 20:
        raise RuntimeError("Dataset too small or unreadable. Need at least 20 images.")

    return file_paths, labels, class_names


def build_splits(dataset_dir: Path) -> SplitData:
    files, labels, class_names = discover_dataset(dataset_dir)

    train_files, temp_files, train_labels, temp_labels = train_test_split(
        files,
        labels,
        test_size=0.3,
        random_state=SEED,
        stratify=labels,
    )

    val_files, test_files, val_labels, test_labels = train_test_split(
        temp_files,
        temp_labels,
        test_size=0.5,
        random_state=SEED,
        stratify=temp_labels,
    )

    return SplitData(
        train_files=train_files,
        train_labels=train_labels,
        val_files=val_files,
        val_labels=val_labels,
        test_files=test_files,
        test_labels=test_labels,
        class_names=class_names,
    )


def decode_image(path: tf.Tensor, label: tf.Tensor, image_size: int) -> Tuple[tf.Tensor, tf.Tensor]:
    img = tf.io.read_file(path)
    img = tf.io.decode_image(img, channels=3, expand_animations=False)
    img = tf.image.resize(img, [image_size, image_size])
    img = tf.cast(img, tf.float32)
    return img, label


def make_dataset(
    files: Sequence[Path],
    labels: Sequence[int],
    image_size: int,
    batch_size: int,
    training: bool,
) -> tf.data.Dataset:
    file_str = [str(p) for p in files]
    ds = tf.data.Dataset.from_tensor_slices((file_str, list(labels)))
    if training:
        ds = ds.shuffle(len(file_str), seed=SEED, reshuffle_each_iteration=True)
    ds = ds.map(lambda p, l: decode_image(p, l, image_size), num_parallel_calls=tf.data.AUTOTUNE)
    ds = ds.batch(batch_size).prefetch(tf.data.AUTOTUNE)
    return ds


def build_augmentation(level: str) -> tf.keras.Sequential:
    if level == "light":
        layers = [
            tf.keras.layers.RandomFlip("horizontal"),
            tf.keras.layers.RandomRotation(0.03),
        ]
    elif level == "high":
        layers = [
            tf.keras.layers.RandomFlip("horizontal_and_vertical"),
            tf.keras.layers.RandomRotation(0.1),
            tf.keras.layers.RandomZoom(0.18),
            tf.keras.layers.RandomContrast(0.25),
            tf.keras.layers.RandomTranslation(0.08, 0.08),
        ]
    else:  # medium
        layers = [
            tf.keras.layers.RandomFlip("horizontal"),
            tf.keras.layers.RandomRotation(0.06),
            tf.keras.layers.RandomZoom(0.1),
            tf.keras.layers.RandomContrast(0.15),
        ]
    return tf.keras.Sequential(layers, name=f"augmentation_{level}")


def build_backbone(backbone: str, image_size: int) -> tf.keras.Model:
    if backbone == "mobilenet_v3_large":
        return tf.keras.applications.MobileNetV3Large(
            input_shape=(image_size, image_size, 3),
            include_top=False,
            weights="imagenet",
        )
    if backbone == "efficientnet_v2_b0":
        return tf.keras.applications.EfficientNetV2B0(
            input_shape=(image_size, image_size, 3),
            include_top=False,
            weights="imagenet",
        )

    return tf.keras.applications.MobileNetV3Small(
        input_shape=(image_size, image_size, 3),
        include_top=False,
        weights="imagenet",
    )


def preprocess_for_backbone(backbone: str, x: tf.Tensor) -> tf.Tensor:
    if backbone.startswith("mobilenet_v3"):
        return tf.keras.applications.mobilenet_v3.preprocess_input(x)
    if backbone == "efficientnet_v2_b0":
        return tf.keras.applications.efficientnet_v2.preprocess_input(x)
    return x


def build_model(num_classes: int, config: TrainConfig) -> Tuple[tf.keras.Model, tf.keras.Model]:
    inputs = tf.keras.Input(shape=(config.image_size, config.image_size, 3), name="image")
    augmentation = build_augmentation(config.augmentation)

    base_model = build_backbone(config.backbone, config.image_size)
    base_model.trainable = False

    x = augmentation(inputs)
    x = preprocess_for_backbone(config.backbone, x)
    x = base_model(x, training=False)
    x = tf.keras.layers.Dropout(config.dropout)(x)
    # Compatibility note: avoid Dense -> FULLY_CONNECTED(v12), which fails on
    # some mobile LiteRT/TFLite runtimes. 1x1 conv + GAP keeps ops portable.
    x = tf.keras.layers.Conv2D(
        filters=num_classes,
        kernel_size=1,
        padding="same",
        activation=None,
        name="class_conv",
    )(x)
    x = tf.keras.layers.GlobalAveragePooling2D(name="class_gap")(x)
    outputs = tf.keras.layers.Softmax(name="class_prob")(x)

    model = tf.keras.Model(inputs=inputs, outputs=outputs)
    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=config.head_lr),
        loss=tf.keras.losses.SparseCategoricalCrossentropy(),
        metrics=[tf.keras.metrics.SparseCategoricalAccuracy(name="accuracy")],
    )
    return model, base_model


def apply_fine_tune_settings(base_model: tf.keras.Model, fraction: float) -> None:
    if fraction <= 0:
        return

    base_model.trainable = True
    total_layers = len(base_model.layers)
    unfreeze_from = max(0, int(total_layers * (1.0 - fraction)))

    for idx, layer in enumerate(base_model.layers):
        layer.trainable = idx >= unfreeze_from
        if isinstance(layer, tf.keras.layers.BatchNormalization):
            layer.trainable = False


def compute_class_weights(labels: Sequence[int], num_classes: int) -> Dict[int, float]:
    counts = np.bincount(np.array(labels), minlength=num_classes)
    total = counts.sum()
    if total == 0:
        return {i: 1.0 for i in range(num_classes)}

    weights: Dict[int, float] = {}
    for idx, count in enumerate(counts):
        weights[idx] = float(total / (num_classes * max(count, 1)))
    return weights


def merge_histories(h1: tf.keras.callbacks.History, h2: tf.keras.callbacks.History | None) -> Dict[str, List[float]]:
    merged = {k: [float(vv) for vv in vals] for k, vals in h1.history.items()}
    if h2 is None:
        return merged

    for k, vals in h2.history.items():
        merged.setdefault(k, [])
        merged[k].extend(float(vv) for vv in vals)
    return merged


def representative_dataset(files: Sequence[Path], image_size: int, limit: int = 256):
    sample = files[: min(limit, len(files))]

    def gen():
        for p in sample:
            img = tf.io.read_file(str(p))
            img = tf.io.decode_image(img, channels=3, expand_animations=False)
            img = tf.image.resize(img, [image_size, image_size])
            img = tf.cast(img, tf.float32)
            img = tf.expand_dims(img, axis=0)
            yield [img]

    return gen


def convert_tflite(model: tf.keras.Model, config: TrainConfig, split: SplitData) -> Tuple[bytes, str]:
    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    actual_quant = config.quantization

    if config.quantization == "none":
        return converter.convert(), actual_quant

    converter.optimizations = [tf.lite.Optimize.DEFAULT]

    if config.quantization == "float16":
        converter.target_spec.supported_types = [tf.float16]
        return converter.convert(), actual_quant

    if config.quantization == "int8":
        try:
            converter.representative_dataset = representative_dataset(split.train_files, config.image_size)
            converter.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS_INT8]
            converter.inference_input_type = tf.float32
            converter.inference_output_type = tf.float32
            return converter.convert(), actual_quant
        except Exception:
            # Fallback to dynamic quantization if full int8 conversion fails on this graph.
            fallback = tf.lite.TFLiteConverter.from_keras_model(model)
            fallback.optimizations = [tf.lite.Optimize.DEFAULT]
            return fallback.convert(), "dynamic"

    # dynamic
    return converter.convert(), actual_quant


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def write_json(path: Path, payload: Dict) -> None:
    path.write_text(json.dumps(payload, indent=2), encoding="utf-8")


def resolve_config(args: argparse.Namespace) -> TrainConfig:
    base = PROFILE_DEFAULTS[args.profile]
    cfg = TrainConfig(**base.__dict__)

    if args.backbone is not None:
        cfg.backbone = args.backbone
    if args.image_size is not None:
        cfg.image_size = args.image_size
    if args.batch_size is not None:
        cfg.batch_size = args.batch_size

    # Backward compatibility with old --epochs flag.
    if args.epochs is not None and args.head_epochs is None:
        cfg.head_epochs = args.epochs

    if args.head_epochs is not None:
        cfg.head_epochs = args.head_epochs
    if args.fine_tune_epochs is not None:
        cfg.fine_tune_epochs = args.fine_tune_epochs

    if args.dropout is not None:
        cfg.dropout = args.dropout
    if args.head_lr is not None:
        cfg.head_lr = args.head_lr
    if args.fine_tune_lr is not None:
        cfg.fine_tune_lr = args.fine_tune_lr

    if args.augmentation is not None:
        cfg.augmentation = args.augmentation
    if args.quantization is not None:
        cfg.quantization = args.quantization

    if args.class_weights is not None:
        cfg.class_weights = args.class_weights
    if args.fine_tune_fraction is not None:
        cfg.fine_tune_fraction = args.fine_tune_fraction

    return cfg


def train_and_export(dataset_dir: Path, artifacts_dir: Path, version: str, config: TrainConfig) -> None:
    set_seed()

    split = build_splits(dataset_dir)

    train_ds = make_dataset(split.train_files, split.train_labels, config.image_size, config.batch_size, training=True)
    val_ds = make_dataset(split.val_files, split.val_labels, config.image_size, config.batch_size, training=False)
    test_ds = make_dataset(split.test_files, split.test_labels, config.image_size, config.batch_size, training=False)

    class_weight = None
    if config.class_weights:
        class_weight = compute_class_weights(split.train_labels, len(split.class_names))

    model, base_model = build_model(num_classes=len(split.class_names), config=config)

    callbacks = [
        tf.keras.callbacks.EarlyStopping(monitor="val_accuracy", patience=4, restore_best_weights=True),
        tf.keras.callbacks.ReduceLROnPlateau(monitor="val_loss", factor=0.2, patience=2, min_lr=1e-6),
    ]

    history_head = model.fit(
        train_ds,
        validation_data=val_ds,
        epochs=config.head_epochs,
        callbacks=callbacks,
        class_weight=class_weight,
        verbose=2,
    )

    history_ft = None
    total_epochs = config.head_epochs

    if config.fine_tune_epochs > 0 and config.fine_tune_fraction > 0:
        apply_fine_tune_settings(base_model, config.fine_tune_fraction)
        model.compile(
            optimizer=tf.keras.optimizers.Adam(learning_rate=config.fine_tune_lr),
            loss=tf.keras.losses.SparseCategoricalCrossentropy(),
            metrics=[tf.keras.metrics.SparseCategoricalAccuracy(name="accuracy")],
        )

        total_epochs += config.fine_tune_epochs
        history_ft = model.fit(
            train_ds,
            validation_data=val_ds,
            epochs=total_epochs,
            initial_epoch=config.head_epochs,
            callbacks=callbacks,
            class_weight=class_weight,
            verbose=2,
        )

    test_loss, test_acc = model.evaluate(test_ds, verbose=0)
    probs = model.predict(test_ds, verbose=0)
    y_pred = probs.argmax(axis=1).tolist()
    y_true = list(split.test_labels)

    report = classification_report(y_true, y_pred, target_names=split.class_names, output_dict=True, zero_division=0)
    cm = confusion_matrix(y_true, y_pred).tolist()

    out_dir = artifacts_dir / version
    out_dir.mkdir(parents=True, exist_ok=True)

    labels_path = out_dir / "labels.txt"
    labels_path.write_text("\n".join(split.class_names) + "\n", encoding="utf-8")

    tflite_model, actual_quant = convert_tflite(model, config, split)
    model_path = out_dir / "model.tflite"
    model_path.write_bytes(tflite_model)

    history_payload = merge_histories(history_head, history_ft)
    metrics_payload = {
        "version": version,
        "profile": config.profile,
        "backbone": config.backbone,
        "imageSize": config.image_size,
        "batchSize": config.batch_size,
        "headEpochs": config.head_epochs,
        "fineTuneEpochs": config.fine_tune_epochs,
        "epochsTrained": total_epochs,
        "dropout": config.dropout,
        "headLr": config.head_lr,
        "fineTuneLr": config.fine_tune_lr,
        "augmentation": config.augmentation,
        "requestedQuantization": config.quantization,
        "actualQuantization": actual_quant,
        "classWeights": class_weight,
        "test": {"loss": float(test_loss), "accuracy": float(test_acc)},
        "classificationReport": report,
        "confusionMatrix": cm,
        "classNames": split.class_names,
        "splitCounts": {
            "train": len(split.train_files),
            "val": len(split.val_files),
            "test": len(split.test_files),
        },
        "history": history_payload,
    }
    write_json(out_dir / "metrics.json", metrics_payload)

    checksums_payload = {
        "version": version,
        "modelSha256": sha256_file(model_path),
        "labelsSha256": sha256_file(labels_path),
    }
    write_json(out_dir / "checksums.json", checksums_payload)

    print(f"Artifacts exported to: {out_dir}")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Train rice leaf disease classifier and export TFLite artifacts.")
    parser.add_argument("--dataset-dir", type=Path, required=True)
    parser.add_argument("--artifacts-dir", type=Path, required=True)
    parser.add_argument("--version", type=str, default="v1")

    parser.add_argument("--profile", type=str, default="baseline", choices=list(PROFILE_DEFAULTS.keys()))
    parser.add_argument(
        "--backbone",
        type=str,
        choices=["mobilenet_v3_small", "mobilenet_v3_large", "efficientnet_v2_b0"],
        default=None,
    )
    parser.add_argument("--image-size", type=int, default=None)
    parser.add_argument("--batch-size", type=int, default=None)

    # backward compatibility with previous script interface
    parser.add_argument("--epochs", type=int, default=None)

    parser.add_argument("--head-epochs", type=int, default=None)
    parser.add_argument("--fine-tune-epochs", type=int, default=None)
    parser.add_argument("--fine-tune-fraction", type=float, default=None)

    parser.add_argument("--dropout", type=float, default=None)
    parser.add_argument("--head-lr", type=float, default=None)
    parser.add_argument("--fine-tune-lr", type=float, default=None)

    parser.add_argument("--augmentation", type=str, choices=["light", "medium", "high"], default=None)
    parser.add_argument(
        "--quantization",
        type=str,
        choices=["none", "dynamic", "float16", "int8"],
        default=None,
    )

    parser.add_argument("--class-weights", dest="class_weights", action="store_true")
    parser.add_argument("--no-class-weights", dest="class_weights", action="store_false")
    parser.set_defaults(class_weights=None)

    return parser.parse_args()


def main() -> None:
    args = parse_args()
    config = resolve_config(args)
    train_and_export(
        dataset_dir=args.dataset_dir,
        artifacts_dir=args.artifacts_dir,
        version=args.version,
        config=config,
    )


if __name__ == "__main__":
    main()
