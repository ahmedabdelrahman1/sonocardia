# # import os
# # import librosa
# # import librosa.display
# # import numpy as np
# # import pandas as pd
# # import tensorflow as tf
# # import matplotlib.pyplot as plt
# # from tqdm import tqdm  # Added for progress bars
# # from sklearn.model_selection import train_test_split
# # from sklearn.ensemble import RandomForestClassifier
# # from sklearn.metrics import accuracy_score
# # from xgboost import XGBClassifier
# # from tensorflow.keras.models import Sequential
# # from tensorflow.keras.layers import Conv2D, MaxPooling2D, Flatten, Dense, Dropout, LSTM
# # from tensorflow.keras.utils import to_categorical
# # from tensorflow.keras.preprocessing.sequence import pad_sequences
# #########################################################################################

# import os
# import numpy as np
# import pandas as pd
# import librosa
# from sklearn.model_selection import train_test_split
# from sklearn.ensemble import RandomForestClassifier
# from sklearn.svm import SVC
# from tensorflow.keras.models import Sequential
# from tensorflow.keras.layers import Conv2D, MaxPooling2D, Flatten, Dense, Dropout, LSTM
# from tensorflow.keras.utils import to_categorical
# from tensorflow.keras.preprocessing.sequence import pad_sequences
# from sklearn.preprocessing import LabelEncoder
# from sklearn.metrics import classification_report
# from tqdm import tqdm

# # Audio Preprocessing
# def preprocess_audio(file_path, sr=22050, n_mfcc=13, max_length=200):
#     y, _ = librosa.load(file_path, sr=sr)
#     y = librosa.util.normalize(y)
#     mfccs = librosa.feature.mfcc(y=y, sr=sr, n_mfcc=n_mfcc)
#     mfccs = pad_sequences([mfccs.T], maxlen=max_length, dtype='float32', padding='post', truncating='post')[0]
#     return mfccs

# # Data Loading and Augmentation
# def load_dataset(audio_folder, csv_file, augment=True):
#     df = pd.read_csv(csv_file)
#     X, y = [], []

#     for _, row in tqdm(df.iterrows(), total=df.shape[0], desc="Processing dataset"):
#         patient_id = str(row['Patient ID'])
#         murmur = row['Murmur']
#         patient_folder = os.path.join(audio_folder, patient_id)

#         if os.path.exists(patient_folder):
#             for file in os.listdir(patient_folder):
#                 if file.endswith(('.wav', '.mp3')):
#                     file_path = os.path.join(patient_folder, file)
#                     mfccs = preprocess_audio(file_path)
#                     X.append(mfccs)
#                     y.append(murmur)

#                     if augment:
#                         for _ in range(2):
#                             augmented_mfccs = preprocess_audio(file_path, sr=np.random.randint(20000, 24000))
#                             X.append(augmented_mfccs)
#                             y.append(murmur)

#     return np.array(X), np.array(y)

# # Train-Test Split
# def split_data(X, y, test_size=0.2, random_state=42):
#     le = LabelEncoder()
#     y_encoded = le.fit_transform(y)
#     y_categorical = to_categorical(y_encoded)

#     X_train, X_test, y_train, y_test = train_test_split(X, y_categorical, test_size=test_size, random_state=random_state, stratify=y_categorical)
#     return X_train, X_test, y_train, y_test, le

# # Build Models
# def train_cnn_model(X_train, y_train, X_test, y_test, epochs=10, batch_size=32):
#     model = Sequential([
#         Conv2D(32, (3, 3), activation='relu', input_shape=(X_train.shape[1], X_train.shape[2], 1)),
#         MaxPooling2D((2, 2)),
#         Conv2D(64, (3, 3), activation='relu'),
#         MaxPooling2D((2, 2)),
#         Flatten(),
#         Dense(128, activation='relu'),
#         Dropout(0.5),
#         Dense(y_train.shape[1], activation='softmax')
#     ])
#     model.compile(optimizer='adam', loss='categorical_crossentropy', metrics=['accuracy'])
#     model.fit(np.expand_dims(X_train, axis=-1), y_train, validation_data=(np.expand_dims(X_test, axis=-1), y_test), epochs=epochs, batch_size=batch_size, verbose=0)
#     return model

# def train_lstm_model(X_train, y_train, X_test, y_test, epochs=10, batch_size=32):
#     model = Sequential([
#         LSTM(64, input_shape=(X_train.shape[1], X_train.shape[2]), return_sequences=False),
#         Dense(128, activation='relu'),
#         Dropout(0.5),
#         Dense(y_train.shape[1], activation='softmax')
#     ])
#     model.compile(optimizer='adam', loss='categorical_crossentropy', metrics=['accuracy'])
#     model.fit(X_train, y_train, validation_data=(X_test, y_test), epochs=epochs, batch_size=batch_size, verbose=0)
#     return model

# def train_rf_model(X_train, y_train, X_test, y_test):
#     X_train_flat = X_train.reshape(X_train.shape[0], -1)
#     X_test_flat = X_test.reshape(X_test.shape[0], -1)
#     model = RandomForestClassifier(n_estimators=100, random_state=42)
#     model.fit(X_train_flat, np.argmax(y_train, axis=1))
#     return model

# def train_svm_model(X_train, y_train, X_test, y_test):
#     X_train_flat = X_train.reshape(X_train.shape[0], -1)
#     X_test_flat = X_test.reshape(X_test.shape[0], -1)
#     model = SVC(kernel='rbf', C=1, gamma='auto')
#     model.fit(X_train_flat, np.argmax(y_train, axis=1))
#     return model

# # Main Function
# def main():
#     audio_folder = "AI models/Severity Model/Organized_Patients_final"
#     csv_file = "AI models/Severity Model/Severity_training_data.csv"

#     X, y = load_dataset(audio_folder, csv_file)
#     X_train, X_test, y_train, y_test, le = split_data(X, y)

#     cnn_model = train_cnn_model(X_train, y_train, X_test, y_test)
#     lstm_model = train_lstm_model(X_train, y_train, X_test, y_test)
#     rf_model = train_rf_model(X_train, y_train, X_test, y_test)
#     svm_model = train_svm_model(X_train, y_train, X_test, y_test)

#     print(f"CNN Accuracy: {cnn_model.evaluate(np.expand_dims(X_test, axis=-1), y_test)[1] * 100:.2f}%")
#     print(f"LSTM Accuracy: {lstm_model.evaluate(X_test, y_test)[1] * 100:.2f}%")
#     print(f"Random Forest Accuracy: {rf_model.score(X_test.reshape(X_test.shape[0], -1), np.argmax(y_test, axis=1)) * 100:.2f}%")
#     print(f"SVM Accuracy: {svm_model.score(X_test.reshape(X_test.shape[0], -1), np.argmax(y_test, axis=1)) * 100:.2f}%")

#     y_pred = cnn_model.predict(np.expand_dims(X_test, axis=-1))
#     print("\nClassification Report:")
#     print(classification_report(np.argmax(y_test, axis=1), np.argmax(y_pred, axis=1), target_names=le.classes_))

# if __name__ == "__main__":
#     main()

############################################################################################################################
############################################### TEST PRE discussion ################################################## 

############################################                                       TEST3333333333333333333333333333333333333

import os
import librosa
import numpy as np
import pandas as pd
import tensorflow as tf
import seaborn as sns
import matplotlib.pyplot as plt
from tqdm import tqdm
from sklearn.model_selection import train_test_split
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import accuracy_score, confusion_matrix, classification_report
from xgboost import XGBClassifier
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import Conv2D, MaxPooling2D, Flatten, Dense, Dropout, LSTM, BatchNormalization
from tensorflow.keras.utils import to_categorical
from tensorflow.keras.callbacks import EarlyStopping, ReduceLROnPlateau
from tensorflow.keras.preprocessing.sequence import pad_sequences
from sklearn.preprocessing import StandardScaler
import warnings
warnings.filterwarnings('ignore')

# Enhanced Data Augmentation
def augment_audio(y, sr):
    augmented_audios = []
    # Original
    augmented_audios.append(y)
    
    # Add noise with different intensities
    for noise_factor in [0.005, 0.01]:
        noise = np.random.normal(0, noise_factor, y.shape)
        augmented_audios.append(y + noise)
    
    # Time stretching with different rates
    for rate in [0.8, 1.2]:
        stretched = librosa.effects.time_stretch(y, rate=rate)
        augmented_audios.append(stretched[:len(y)])
    
    # Pitch shifting with different steps
    for steps in [-2, 2]:
        pitched = librosa.effects.pitch_shift(y, sr=sr, n_steps=steps)
        augmented_audios.append(pitched)
    
    return augmented_audios

# Optimized Audio Preprocessing
def load_and_preprocess_audio(file_path, sr=22050, n_mfcc=13, max_length=200):
    try:
        y, sr = librosa.load(file_path, sr=sr)
        y = librosa.util.normalize(y)
        augmented_audios = augment_audio(y, sr)

        mfccs_list = []
        for audio in augmented_audios:
            mfccs = librosa.feature.mfcc(y=audio, sr=sr, n_mfcc=n_mfcc)
            mfccs = librosa.power_to_db(mfccs, ref=np.max)  # Convert to dB scale
            mfccs = mfccs.T
            mfccs = pad_sequences([mfccs], maxlen=max_length, dtype='float32', padding='post', truncating='post')[0]
            mfccs_list.append(mfccs)
        return mfccs_list
    except Exception as e:
        print(f"Error processing {file_path}: {str(e)}")
        return None

# Enhanced Dataset Processing
def process_dataset(audio_folder, csv_file, max_length=200):
    df = pd.read_csv(csv_file)
    X, y = [], []

    for _, row in tqdm(df.iterrows(), total=len(df), desc="Processing audio files"):
        patient_id = str(row['Patient ID'])
        murmur = row['Murmur']

        patient_folder = os.path.join(audio_folder, patient_id)
        if os.path.exists(patient_folder):
            for file in os.listdir(patient_folder):
                if file.endswith(('.wav', '.mp3')):
                    file_path = os.path.join(patient_folder, file)
                    mfccs_list = load_and_preprocess_audio(file_path, max_length=max_length)
                    if mfccs_list is not None:
                        X.extend(mfccs_list)
                        y.extend([murmur] * len(mfccs_list))

    return np.array(X), np.array(y)

# Improved CNN Model
def build_cnn_model(input_shape, num_classes):
    model = Sequential([
        Conv2D(32, (3, 3), activation='relu', input_shape=input_shape, padding='same'),
        BatchNormalization(),
        MaxPooling2D((2, 2)),
        Conv2D(64, (3, 3), activation='relu', padding='same'),
        BatchNormalization(),
        MaxPooling2D((2, 2)),
        Conv2D(128, (3, 3), activation='relu', padding='same'),
        BatchNormalization(),
        MaxPooling2D((2, 2)),
        Flatten(),
        Dense(256, activation='relu'),
        BatchNormalization(),
        Dropout(0.5),
        Dense(128, activation='relu'),
        BatchNormalization(),
        Dropout(0.3),
        Dense(num_classes, activation='softmax')
    ])
    model.compile(optimizer='adam', loss='categorical_crossentropy', metrics=['accuracy'])
    return model

# Improved LSTM Model
def build_lstm_model(input_shape, num_classes):
    model = Sequential([
        LSTM(128, input_shape=input_shape, return_sequences=True),
        BatchNormalization(),
        Dropout(0.3),
        LSTM(64, return_sequences=False),
        BatchNormalization(),
        Dropout(0.3),
        Dense(128, activation='relu'),
        BatchNormalization(),
        Dropout(0.3),
        Dense(num_classes, activation='softmax')
    ])
    model.compile(optimizer='adam', loss='categorical_crossentropy', metrics=['accuracy'])
    return model

# Plot Confusion Matrix
def plot_confusion_matrix(y_true, y_pred, classes, model_name):
    cm = confusion_matrix(y_true, y_pred)
    plt.figure(figsize=(10, 8))
    sns.heatmap(cm, annot=True, fmt='d', cmap='Blues',
                xticklabels=classes, yticklabels=classes)
    plt.title(f'Confusion Matrix - {model_name}')
    plt.ylabel('True Label')
    plt.xlabel('Predicted Label')
    plt.tight_layout()
    plt.show()

def print_model_summary(model_accuracies):
    print("\n" + "="*50)
    print("MODEL PERFORMANCE SUMMARY")
    print("="*50)
    
    # Find the best model
    best_model = max(model_accuracies.items(), key=lambda x: x[1])
    
    # Print all accuracies with formatting
    for model, accuracy in model_accuracies.items():
        print(f"{model:15} Accuracy: {accuracy:.2f}%")
        if model == best_model[0]:
            print(f"{'':15} *** BEST MODEL ***")
    
    print("="*50)

def main():
    # Paths
    audio_folder = "Grad_Pro/AI models/Severity Model/Organized_Patients_final"
    csv_file = "Grad_Pro/AI models/Severity Model/Severity_training_data.csv"

    # Load and preprocess data
    print("Loading and preprocessing data...")
    X, y = process_dataset(audio_folder, csv_file)
    X = np.expand_dims(X, axis=-1)

    # Encode labels
    unique_labels = list(set(y))
    label_to_index = {label: idx for idx, label in enumerate(unique_labels)}
    y_encoded = np.array([label_to_index[label] for label in y])
    y_categorical = to_categorical(y_encoded)

    # Train-test split
    X_train, X_test, y_train, y_test = train_test_split(X, y_categorical, test_size=0.2, random_state=42, stratify=y_categorical)

    # Callbacks for deep learning models
    callbacks = [
        EarlyStopping(patience=5, restore_best_weights=True),
        ReduceLROnPlateau(factor=0.2, patience=3, min_lr=1e-6)
    ]

    # Train and evaluate models
    models = {
        'CNN': (build_cnn_model(X_train.shape[1:], len(unique_labels)), X_train, X_test),
        'LSTM': (build_lstm_model((X_train.shape[1], X_train.shape[2]), len(unique_labels)), 
                X_train.reshape(X_train.shape[0], X_train.shape[1], -1),
                X_test.reshape(X_test.shape[0], X_test.shape[1], -1)),
        'Random Forest': (RandomForestClassifier(n_estimators=200, n_jobs=-1, random_state=42),
                        X_train.reshape(X_train.shape[0], -1),
                        X_test.reshape(X_test.shape[0], -1)),
        'XGBoost': (XGBClassifier(n_estimators=200, n_jobs=-1, random_state=42),
                   X_train.reshape(X_train.shape[0], -1),
                   X_test.reshape(X_test.shape[0], -1))
    }

    # Store accuracies in a dictionary
    model_accuracies = {}
    
    for name, (model, X_train_m, X_test_m) in models.items():
        print(f"\nTraining {name} model...")
        if name in ['CNN', 'LSTM']:
            model.fit(X_train_m, y_train, validation_data=(X_test_m, y_test),
                     epochs=11, batch_size=32, callbacks=callbacks, verbose=1)
            y_pred = np.argmax(model.predict(X_test_m), axis=1)
        else:
            model.fit(X_train_m, np.argmax(y_train, axis=1))
            y_pred = model.predict(X_test_m)

        # Evaluate and plot results
        accuracy = accuracy_score(np.argmax(y_test, axis=1), y_pred)
        model_accuracies[name] = accuracy * 100  # Store accuracy
        
        print(f"{name} Accuracy: {accuracy * 100:.2f}%")
        print("\nClassification Report:")
        print(classification_report(np.argmax(y_test, axis=1), y_pred, target_names=unique_labels))
        plot_confusion_matrix(np.argmax(y_test, axis=1), y_pred, unique_labels, name)

    # Print final summary
    print_model_summary(model_accuracies)

if __name__ == "__main__":
    main()