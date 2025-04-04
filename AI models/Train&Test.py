# Ensure all labels and ECGs match in length
print(f"Total ECGs: {len(ecgs)}, Age labels: {len(age_labels)}, Sex labels: {len(sex_labels)}")

# Check if the number of ECGs, age, and sex labels are the same
if len(ecgs) == len(age_labels) == len(sex_labels):
    # Resample ECG signals to the same length
    max_length = max([ecg.shape[0] for ecg in ecgs])  # Find the maximum length
    ecgs_resampled = []
    for ecg in ecgs:
        if ecg.shape[0] < max_length:
            # Resample to the target length
            ecg_resampled = np.pad(ecg, ((0, max_length - ecg.shape[0]), (0, 0)), 'constant', constant_values=0)
        else:
            ecg_resampled = ecg[:max_length]  # Truncate if the signal is longer
        ecgs_resampled.append(ecg_resampled)

    # Convert to numpy arrays
    ecgs = np.array([ecg.flatten() for ecg in ecgs_resampled])  # Flatten ECG signals
    age_labels = np.array(age_labels)
    sex_labels = np.array(sex_labels)

    # Train-test split
    X_train, X_test, y_age_train, y_age_test, y_sex_train, y_sex_test = train_test_split(
        ecgs, age_labels, sex_labels, test_size=0.2, random_state=42
    )