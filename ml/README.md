# ML Pipeline (Mac Local Training)

This folder contains scripts to train and export the paddy leaf disease model for the Flutter app.

## 1. Create virtual env

```bash
cd ml
python3.13 -m venv .venv
source .venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt
```

## 2. Download dataset

Option A (Kaggle CLI):

```bash
export KAGGLE_USERNAME="your_username"
export KAGGLE_KEY="your_key"
./scripts/download_dataset.sh
```

Option B (manual zip):

Place the zip in `ml/data/raw/rice-leaf-disease-image.zip`, then run:

```bash
./scripts/download_dataset.sh --skip-download
```

Option C (Kaggle direct API URL):

If you already have Kaggle authenticated in your environment, the script can also try direct download without explicit `KAGGLE_USERNAME/KAGGLE_KEY`.

## 3. Train and export

### Option A: single profile

```bash
python scripts/train_and_export.py \
  --dataset-dir data/raw/rice-leaf-disease-image \
  --artifacts-dir artifacts \
  --version v2-fast \
  --profile fast
```

Available profiles:

- `baseline`: compatible default behavior
- `fast`: faster/smaller MobileNetV3Small export
- `accurate`: stronger augmentation + fine-tuning + larger backbone

Compatibility note:

- The export head uses `Conv2D(1x1) + GlobalAveragePooling + Softmax` (instead of Dense) to avoid `FULLY_CONNECTED v12`, which can fail on some mobile LiteRT runtimes.

### Option B: train both v2 profiles

```bash
./scripts/run_v2_profiles.sh
```

This writes:

- `artifacts/<version>/model.tflite`
- `artifacts/<version>/labels.txt`
- `artifacts/<version>/metrics.json`
- `artifacts/<version>/checksums.json`

## 4. Verify export

```bash
python scripts/verify_artifacts.py --artifact-dir artifacts/v2-fast
```

## 5. Publish model to Firebase

Requires a service account key JSON with Firestore + Storage access.

```bash
export GOOGLE_APPLICATION_CREDENTIALS="/abs/path/service-account.json"
python scripts/publish_model_to_firebase.py \
  --project-id <firebase-project-id> \
  --bucket <firebase-storage-bucket> \
  --artifact-dir artifacts/v2-accurate
```
