pip install -q wfdb

hea_path = "/content/drive/MyDrive/ptb-diagnostic-ecg-database-1.0.0/patient012/s0043lre.hea"

with open(hea_path, "r") as f:
    header_lines = f.readlines()

# Print header
print("🔍 Header preview:")
for line in header_lines:
    print(line.strip())

import os
import numpy as np
import wfdb
from tensorflow.keras import layers
from sklearn.model_selection import train_test_split
from sklearn.linear_model import LogisticRegression, LinearRegression
from sklearn.metrics import accuracy_score, mean_squared_error, r2_score
from google.colab import drive
from scipy.signal import resample

# Mount Google Drive
drive.mount('/content/drive')

# Define dataset path
dataset_path = "/content/drive/MyDrive/ptb-diagnostic-ecg-database-1.0.0"

ecgs = []
age_labels = []
sex_labels = []
target_fs = 250  # Target frequency after downsampling

def extract_age_and_sex(header_lines):
    """Extract age and sex information from header."""
    age = None
    sex = None
    for line in header_lines:
        if "age" in line.lower():
            try:
                age = int(line.split(":")[1].strip())  # Extract age
            except ValueError:
                pass
        if "sex" in line.lower():
            sex = 1 if "male" in line.lower() else 0  # Male = 1, Female = 0
    return age, sex

# Read and preprocess ECGs
for patient in os.listdir(dataset_path):
    patient_path = os.path.join(dataset_path, patient)
    if os.path.isdir(patient_path):
        for file in os.listdir(patient_path):
            if file.endswith(".dat"):
                record_name = file.replace(".dat", "")
                record_path = os.path.join(patient_path, record_name)

                try:
                    # Read ECG signal
                    signals, fields = wfdb.rdsamp(record_path)

                    # Use 3 leads instead of 12 (I, II, V1)
                    if signals.shape[1] >= 3:
                        selected_leads = signals[:, [0, 1, 6]]  # Lead I, II, V1
                    else:
                        continue  # Skip if not enough leads

                    # Downsample to 250 Hz
                    if fields["fs"] > target_fs:
                        num_samples = int(selected_leads.shape[0] * target_fs / fields["fs"])
                        selected_leads = resample(selected_leads, num_samples)

                    # Extract age and sex information from the header
                    hea_path = record_path + ".hea"
                    with open(hea_path, "r") as f:
                        header_lines = f.readlines()
                        age, sex = extract_age_and_sex(header_lines)
                        if age is not None and sex is not None:
                            ecgs.append(selected_leads)
                            age_labels.append(age)
                            sex_labels.append(sex)
                except Exception as e:
                    print(f"Skipping unreadable file: {record_name} due to {e}")
