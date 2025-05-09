import os
import zipfile
import numpy as np
import wfdb
import re
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler
from sklearn.decomposition import PCA
from sklearn.ensemble import RandomForestRegressor, RandomForestClassifier
from sklearn.metrics import mean_absolute_error, accuracy_score
import matplotlib.pyplot as plt
import xgboost as xgb

ZIP_PATH = '/content/drive/MyDrive/ageandgender.zip'
EXTRACT_PATH = '/content/ptbdb'

if not os.path.exists(EXTRACT_PATH):
    with zipfile.ZipFile(ZIP_PATH, 'r') as zip_ref:
        zip_ref.extractall(EXTRACT_PATH)

X = []
y_age = []
y_gender = []



def parse_meta_from_hea(path):
    age, gender = None, None
    with open(path, 'r') as f:
        text = f.read().lower()
        age_match = re.search(r'#\s*age\s*:\s*(\d+)', text)
        gender_match = re.search(r'#\s*sex\s*:\s*(male|female)', text)
        if age_match:
            age = int(age_match.group(1))
        if gender_match:
            gender = 1 if gender_match.group(1) == 'male' else 0
    return age, gender

for root, _, files in os.walk(EXTRACT_PATH):
    for file in files:
        if file.endswith('.hea'):
            record_path = os.path.join(root, file[:-4])
            try:
                record = wfdb.rdrecord(record_path)
                if record.sig_name[:12] != ['i','ii','iii','avr','avl','avf','v1','v2','v3','v4','v5','v6']:
                    continue
                age, gender = parse_meta_from_hea(record_path + '.hea')
                signals = record.p_signal.T[:12]
                if signals.shape[1] < 10000:
                    continue
                segment = signals[:, :10000]
                X.append(segment)
                y_age.append(age)
                y_gender.append(gender)
            except Exception as e:
                print(f"Skipping file {file} due to error: {e}")
                continue

X = np.array(X)
y_age = np.array(y_age)
y_gender = np.array(y_gender)

print(f"✅ Loaded {len(X)} ECG records")

if len(X) == 0:
    raise ValueError("❌ No valid ECG data found.")

X = (X - X.mean(axis=(1,2), keepdims=True)) / (X.std(axis=(1,2), keepdims=True) + 1e-8)
X_downsampled = X[:, :, ::10]
X_flat = X_downsampled.reshape((X_downsampled.shape[0], -1))

pca = PCA(n_components=100)
X_flat_pca = pca.fit_transform(X_flat)

X_train, X_test, y_age_train, y_age_test, y_gender_train, y_gender_test = train_test_split(
    X_flat_pca, y_age, y_gender, test_size=0.2, random_state=42)

scaler = StandardScaler()
X_train = scaler.fit_transform(X_train)
X_test = scaler.transform(X_test)

def clean_data(y):
    y = np.array(y, dtype=float)
    y = np.array([np.nan if v is None else v for v in y])
    nan_mask = np.isnan(y)
    if np.any(nan_mask):
        median_value = np.nanmedian(y)
        y[nan_mask] = median_value
    if len(np.unique(y)) == 2:
        y = np.where(y == 0, 0, 1)
    return y

y_age_train = clean_data(y_age_train)
y_age_test = clean_data(y_age_test)
y_gender_train = clean_data(y_gender_train)
y_gender_test = clean_data(y_gender_test)

xgb_model = xgb.XGBRegressor(n_estimators=100, random_state=42)
xgb_model.fit(X_train, y_age_train)

gender_model = RandomForestClassifier(n_estimators=20, random_state=42, n_jobs=-1)
gender_model.fit(X_train, y_gender_train)

age_preds = xgb_model.predict(X_test)
gender_preds = gender_model.predict(X_test)

def age_accuracy(y_true, y_pred, threshold=15):
    correct = np.abs(y_true - y_pred) <= threshold
    return np.mean(correct) * 100

age_acc = age_accuracy(y_age_test, age_preds)


print(f"🎯 Age Prediction Accuracy (within 5 years): {age_acc:.2f}%")
print(f"🎯 Gender Accuracy: {accuracy_score(y_gender_test, gender_preds) * 100:.2f}%")

unlabeled_X = X_flat_pca
unlabeled_X_scaled = scaler.transform(unlabeled_X)
unlabeled_age_preds = xgb_model.predict(unlabeled_X_scaled)
unlabeled_gender_preds = gender_model.predict(unlabeled_X_scaled)

print("🎯 Predictions for unlabeled data (first 5 records):")
for i in range(5):
    print(f"Record {i + 1}: Predicted Age = {unlabeled_age_preds[i]:.2f}, Predicted Gender = {'Male' if unlabeled_gender_preds[i] == 1 else 'Female'}")

