from flask import Flask, request, jsonify
from flask_cors import CORS
import librosa
import numpy as np
import io
import soundfile as sf
from xgboost import XGBClassifier
import os
from tqdm import tqdm
from sklearn.preprocessing import StandardScaler
import joblib
import logging
from tensorflow.keras.models import load_model
from scipy.signal import butter, filtfilt
import pickle
import json
import io
import pandas as pd
import numpy as np
from scipy.signal import butter, filtfilt
from tensorflow.keras.models import load_model
from tensorflow.keras.losses import MeanSquaredError, CategoricalCrossentropy
import re  # For regex pattern matching

logging.basicConfig(
    level=logging.DEBUG,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler("flask_app.log"),
        logging.StreamHandler()
    ]
)
logger = logging.getLogger(__name__)

app = Flask(__name__)
CORS(app)  # Enable CORS for all routes

# Load the trained XGBoost model
MODEL_PATH = r"C:\Users\Ahmed Abd El Rahman\Desktop\GP\AI models\models\best_xgb_model.json"
SCALER_PATH = r"C:\Users\Ahmed Abd El Rahman\Desktop\GP\AI models\models\feature_scaler.joblib"

MURMUR_MODEL_PATH = r"C:\Users\Ahmed Abd El Rahman\Desktop\programming\Severity Model\murmur_severity_model_output\final_model\best_model.h5"
MURMUR_ENCODER_PATH = r"C:\Users\Ahmed Abd El Rahman\Desktop\programming\Severity Model\murmur_severity_model_output\final_model\label_encoders.pkl"

# Add these model paths
ECG_MODEL_PATH = r"C:\Users\Ahmed Abd El Rahman\Desktop\GP\AI models\arrhythmia prediction\Better Results\ecg_prediction_model.h5"
BEAT_TYPE_MAP_PATH = r"C:\Users\Ahmed Abd El Rahman\Desktop\GP\AI models\arrhythmia prediction\Better Resuls\beat_type_map.json"

try:
    model = XGBClassifier()
    model.load_model(MODEL_PATH)
    logger.info(f"XGBoost model loaded successfully from {MODEL_PATH}")
except Exception as e:
    logger.error(f"Failed to load XGBoost model: {e}")
    raise

# Load the fitted scaler
try:
    scaler = joblib.load(SCALER_PATH)
    logger.info(f"Feature scaler loaded successfully from {SCALER_PATH}")
except Exception as e:
    logger.error(f"Failed to load feature scaler: {e}")
    # If scaler cannot be loaded, initialize a new one as fallback
    # (not ideal, but better than crashing)
    logger.warning("Using new unfitted scaler as fallback")
    scaler = StandardScaler()

CLASS_LABELS = ["abnormal", "artifact", "murmur", "normal"]
logger.info(f"Class labels: {CLASS_LABELS}")

# Load murmur characteristics model and encoders
try:
    murmur_model = load_model(MURMUR_MODEL_PATH)
    with open(MURMUR_ENCODER_PATH, 'rb') as f:
        murmur_label_encoders = pickle.load(f)
    logger.info(f"Murmur characteristics model loaded successfully from {MURMUR_MODEL_PATH}")
except Exception as e:
    logger.error(f"Failed to load murmur characteristics model: {e}")
    murmur_model = None
    murmur_label_encoders = None

# Load ECG model and beat type mapping
try:
    ecg_model = load_model(
        ECG_MODEL_PATH,
        custom_objects={
            'MeanSquaredError': MeanSquaredError,
            'CategoricalCrossentropy': CategoricalCrossentropy
        }
    )
    logger.info(f"ECG arrhythmia model loaded successfully from {ECG_MODEL_PATH}")
except Exception as e:
    logger.error(f"Failed to load ECG arrhythmia model: {e}")
    ecg_model = None

# Load beat type mapping
try:
    with open(BEAT_TYPE_MAP_PATH, 'r') as f:
        beat_type_map = json.load(f)
    logger.info(f"Beat type mapping loaded successfully from {BEAT_TYPE_MAP_PATH}")
except Exception as e:
    logger.error(f"Failed to load beat type mapping, using hardcoded map: {e}")
    # HARDCODED FALLBACK - these values might need adjustment based on your model
    beat_type_map = {"0": "A", "1": "N", "2": "V"}

# Add these ECG processing functions
def apply_bandpass_filter(data, lowcut=0.5, highcut=50.0, fs=360, order=5):
    """Apply bandpass filter to remove noise from ECG signal"""
    nyq = 0.5 * fs
    low = lowcut / nyq
    high = highcut / nyq
    b, a = butter(order, [low, high], btype='band')
    return filtfilt(b, a, data)

def find_max_consecutive(beat_types, target_type):
    """Find the longest run of consecutive beats of a given type"""
    max_run = 0
    current_run = 0
    
    for beat in beat_types:
        if beat == target_type:
            current_run += 1
            max_run = max(max_run, current_run)
        else:
            current_run = 0
            
    return max_run

def alternating_pattern(features):
    """Check if the pattern suggests bigeminy (alternating normal and PVC beats)"""
    if features.get('count_N', 0) > 3 and features.get('count_V', 0) > 3:
        if abs(features.get('count_N', 0) - features.get('count_V', 0)) <= 2:
            # Roughly equal counts of N and V beats suggests alternating pattern
            return features.get('consecutive_N', 0) <= 2 and features.get('consecutive_V', 0) <= 2
    return False

def analyze_beat_sequence(predictions_df, window_size=10, step_size=5):
    """
    Analyze sequences of consecutive beat predictions to detect arrhythmia patterns.
    """
    sequence_features = []
    
    # If not enough predictions, return empty list
    if len(predictions_df) < window_size:
        return sequence_features
    
    # Process in sliding windows
    for i in range(0, len(predictions_df) - window_size + 1, step_size):
        window = predictions_df.iloc[i:i+window_size]
        
        # Extract beat types and intervals in this window
        beat_types = window['predicted_beat_type'].tolist()
        rr_intervals = window['predicted_rr_interval'].tolist()
        positions = window['sample_position'].tolist()
        confidence_values = window['confidence'].tolist()
        
        # Calculate beat type counts
        beat_counts = {}
        for beat_type in beat_types:
            beat_counts[beat_type] = beat_counts.get(beat_type, 0) + 1
        
        # Calculate RR interval statistics
        rr_mean = np.mean(rr_intervals)
        rr_std = np.std(rr_intervals)
        rr_variation = rr_std / rr_mean if rr_mean > 0 else 0
        
        # Find max consecutive runs of each beat type
        consecutive_runs = {}
        for beat_type in set(beat_types):
            max_run = find_max_consecutive(beat_types, beat_type)
            consecutive_runs[f"consecutive_{beat_type}"] = max_run
        
        # Create feature dictionary for this window
        feature = {
            'start_pos': positions[0],
            'end_pos': positions[-1],
            'avg_confidence': np.mean(confidence_values),
            'rr_mean': rr_mean,
            'rr_std': rr_std,
            'rr_variation': rr_variation,
        }
        
        # Add beat counts and runs
        for beat_type, count in beat_counts.items():
            feature[f'count_{beat_type}'] = count
            feature[f'percent_{beat_type}'] = count / window_size
        
        # Add consecutive runs
        feature.update(consecutive_runs)
        
        sequence_features.append(feature)
    
    return sequence_features

def detect_arrhythmias(sequence_features):
    """Apply clinical rules to detect arrhythmias from sequence features."""
    arrhythmia_results = []
    
    for features in sequence_features:
        arrhythmias = []
        
        # Rule 1: Ventricular Tachycardia - 3+ consecutive PVCs
        if features.get('consecutive_V', 0) >= 3:
            arrhythmias.append({
                'type': 'Ventricular Tachycardia',
                'confidence': min(0.7 + features.get('consecutive_V', 0) * 0.05, 0.95),
                'severity': 'HIGH',
                'action': 'SEEK EMERGENCY CARE IMMEDIATELY',
                'description': 'A rapid heart rhythm originating from the ventricles, characterized by 3 or more consecutive ventricular beats.'
            })
        
        # Rule 2: Atrial Fibrillation indicators
        if features.get('rr_variation', 0) > 0.1 and features.get('percent_A', 0) > 0.2:
            arrhythmias.append({
                'type': 'Possible Atrial Fibrillation',
                'confidence': min(features.get('rr_variation', 0) * 3, 0.9),
                'severity': 'MEDIUM',
                'action': 'CONSULT DOCTOR SOON',
                'description': 'An irregular heart rhythm with variable RR intervals and presence of atrial premature beats.'
            })
        
        # Rule 3: Frequent PVCs
        if features.get('percent_V', 0) >= 0.1 and features.get('consecutive_V', 0) < 3:
            arrhythmias.append({
                'type': 'Frequent PVCs',
                'confidence': min(features.get('percent_V', 0) * 3, 0.9),
                'severity': 'LOW',
                'action': 'MONITOR AND DISCUSS WITH DOCTOR',
                'description': 'Multiple premature ventricular contractions (PVCs) that may indicate increased cardiac irritability.'
            })
        
        # Rule 4: Ventricular Bigeminy - alternating pattern of normal and PVC
        if alternating_pattern(features):
            arrhythmias.append({
                'type': 'Possible Ventricular Bigeminy',
                'confidence': 0.8,
                'severity': 'MEDIUM',
                'action': 'CONSULT DOCTOR',
                'description': 'A pattern where every other beat is a PVC, creating an alternating pattern of normal and premature beats.'
            })
        
        # Rule 5: Bradycardia (slow heart rate)
        if features.get('rr_mean', 0) > 1.2:  # Less than 50 bpm
            arrhythmias.append({
                'type': 'Bradycardia',
                'confidence': min((features.get('rr_mean', 0) - 1.0) * 2, 0.95),
                'severity': 'MEDIUM' if features.get('rr_mean', 0) > 1.5 else 'LOW',
                'action': 'CONSULT DOCTOR',
                'description': 'Abnormally slow heart rate, which may cause dizziness, fatigue, or fainting.'
            })
        
        # Rule 6: Tachycardia (fast heart rate)
        if features.get('rr_mean', 0) < 0.6 and features.get('percent_N', 0) > 0.7:  # More than 100 bpm
            arrhythmias.append({
                'type': 'Sinus Tachycardia',
                'confidence': min((0.6 - features.get('rr_mean', 0)) * 5, 0.95),
                'severity': 'LOW',
                'action': 'MONITOR AND REST',
                'description': 'Abnormally fast heart rate, which may be normal during exercise or stress.'
            })
        
        if arrhythmias:
            result = {
                'start_position': features['start_pos'],
                'end_position': features['end_pos'],
                'arrhythmias': arrhythmias
            }
            arrhythmia_results.append(result)
    
    return arrhythmia_results

def preprocess_ecg_signals(lead1_data, lead2_data):
    """Preprocess ECG signals for the arrhythmia model"""
    try:
        # Apply bandpass filter
        filtered_lead1 = apply_bandpass_filter(lead1_data)
        filtered_lead2 = apply_bandpass_filter(lead2_data)
        
        # Normalize signals
        mean1, std1 = np.mean(filtered_lead1), np.std(filtered_lead1)
        mean2, std2 = np.mean(filtered_lead2), np.std(filtered_lead2)
        
        if std1 > 0 and std2 > 0:
            normalized_lead1 = (filtered_lead1 - mean1) / std1
            normalized_lead2 = (filtered_lead2 - mean2) / std2
        else:
            logger.warning("Standard deviation is zero, skipping normalization")
            normalized_lead1 = filtered_lead1
            normalized_lead2 = filtered_lead2
            
        return normalized_lead1, normalized_lead2
    except Exception as e:
        logger.error(f"Error preprocessing ECG signals: {e}")
        return None, None

def predict_ecg_beats(lead1_data, lead2_data, num_predictions=20):
    """Predict beat types and intervals from ECG data"""
    if ecg_model is None or beat_type_map is None:
        logger.error("ECG model or beat type mapping not loaded")
        return None
        
    try:
        # Preprocess the signals
        normalized_lead1, normalized_lead2 = preprocess_ecg_signals(lead1_data, lead2_data)
        if normalized_lead1 is None or normalized_lead2 is None:
            return None
            
        # Get data length and window size
        data_length = min(len(normalized_lead1), len(normalized_lead2))
        window_size = 500
        half_window = window_size // 2
        
        # Choose sample points for prediction
        sample_points = np.linspace(
            half_window, 
            data_length - half_window - 1, 
            num_predictions, 
            dtype=int
        )
        
        # Debug the beat type map
        logger.debug(f"Beat type map: {beat_type_map}")
        
        # Make predictions
        predictions = []
        for i, point in enumerate(sample_points):
            start_idx = point - half_window
            end_idx = point + half_window
            
            # Skip if window is out of bounds
            if start_idx < 0 or end_idx > data_length:
                continue
                
            # Extract the window
            lead1_window = normalized_lead1[start_idx:end_idx]
            lead2_window = normalized_lead2[start_idx:end_idx]
            
            # Skip if window is wrong size
            if len(lead1_window) != window_size or len(lead2_window) != window_size:
                continue
                
            # Stack the leads
            beat_window = np.column_stack((lead1_window, lead2_window))
            
            # Add batch dimension
            X = np.expand_dims(beat_window, axis=0)
            
            # Make prediction
            beat_pred, signal_pred, rr_pred = ecg_model.predict(X, verbose=0)
            
            # Interpret results
            pred_beat_idx = np.argmax(beat_pred[0])
            
            # FIXED: Directly use the beat_type_map instead of inverse mapping
            pred_beat_type = beat_type_map.get(str(pred_beat_idx), f"Unknown-{pred_beat_idx}")
            
            pred_confidence = float(beat_pred[0][pred_beat_idx])
            pred_rr = float(rr_pred[0][0])
            
            # Log the beat prediction for debugging
            if i < 5 or i % 20 == 0:  # Log first 5 and then every 20th prediction
                logger.debug(f"Beat {i}: index={pred_beat_idx}, type={pred_beat_type}, confidence={pred_confidence:.2f}")
            
            # Store prediction
            predictions.append({
                'prediction_number': i + 1,
                'sample_position': int(point),
                'predicted_beat_type': pred_beat_type,
                'confidence': pred_confidence,
                'predicted_rr_interval': pred_rr
            })
        
        # Summary of predictions
        beat_counts = {}
        for pred in predictions:
            beat_type = pred['predicted_beat_type']
            beat_counts[beat_type] = beat_counts.get(beat_type, 0) + 1
            
        logger.info(f"Prediction summary: {beat_counts}")
        
        return predictions
        
    except Exception as e:
        logger.error(f"Error in ECG beat prediction: {e}")
        import traceback
        traceback.print_exc()
        return None
    

def simplify_murmur_location(location_str):
    """
    Simplify murmur location combinations into more manageable categories.
    """
    if location_str is None or location_str == '' or location_str == 'Unknown':
        return 'Unknown'
        
    locations = set(location_str.split('+'))
    
    # Define simplified categories
    if len(locations) >= 3:
        return 'Multiple_valves'
    elif 'AV' in locations and 'MV' in locations:
        return 'Left_heart'
    elif 'PV' in locations and 'TV' in locations:
        return 'Right_heart'
    elif 'AV' in locations and ('PV' in locations or 'TV' in locations):
        return 'AV_with_right'
    elif 'MV' in locations and ('PV' in locations or 'TV' in locations):
        return 'MV_with_right'
    elif len(locations) == 1:
        return list(locations)[0]  # Keep single valve as is
    else:
        return 'Other_combination'

def extract_murmur_features(file_path, sr=22050, max_length=200):
    """
    Extract audio features for murmur characteristics prediction.
    Different from the XGBoost model feature extraction.
    """
    try:
        logger.debug(f"Extracting murmur features from: {file_path}")
        # Load audio
        y, sr = librosa.load(file_path, sr=sr)
        y = librosa.util.normalize(y)
        
        # STEP 1: Apply noise filtering
        # Bandpass filter (20-400Hz for heart sounds)
        nyquist = 0.5 * sr
        low = 20 / nyquist
        high = 400 / nyquist
        b, a = butter(4, [low, high], btype='band')
        y = filtfilt(b, a, y)
        
        # Remove baseline wander (below 1Hz)
        high_pass = 1 / nyquist
        b_hp, a_hp = butter(2, high_pass, btype='high')
        y = filtfilt(b_hp, a_hp, y)
        
        # STEP 2: Extract features
        mfccs = librosa.feature.mfcc(y=y, sr=sr, n_mfcc=13)
        spectral_centroid = librosa.feature.spectral_centroid(y=y, sr=sr)
        
        # Use zeros for chroma to avoid potential errors
        chroma_shape = (12, mfccs.shape[1])
        chroma = np.zeros(chroma_shape)
        
        zero_crossing_rate = librosa.feature.zero_crossing_rate(y)
        spectral_rolloff = librosa.feature.spectral_rolloff(y=y, sr=sr)
        spectral_bandwidth = librosa.feature.spectral_bandwidth(y=y, sr=sr)

        # Stack features
        features = np.vstack([
            mfccs, spectral_centroid, chroma,
            zero_crossing_rate, spectral_rolloff, spectral_bandwidth
        ]).T

        # Normalize
        features = (features - np.mean(features, axis=0)) / (np.std(features, axis=0) + 1e-8)

        # Pad or trim
        if features.shape[0] < max_length:
            pad_width = ((0, max_length - features.shape[0]), (0, 0))
            features = np.pad(features, pad_width, mode='constant')
        else:
            features = features[:max_length, :]
        
        logger.debug(f"Successfully extracted murmur features, shape: {features.shape}")
        return features
    except Exception as e:
        logger.error(f"Error extracting murmur features from {file_path}: {e}")
        return np.zeros((max_length, 29)) 
    

def process_murmur_audio_bytes(audio_bytes, sr=22050, max_length=200):
    """
    Process audio bytes for murmur model - different from XGBoost processing
    """
    try:
        # Convert bytes to numpy array
        audio_array, sample_rate = sf.read(io.BytesIO(audio_bytes))
        
        # Convert to mono if stereo
        if len(audio_array.shape) > 1:
            audio_array = np.mean(audio_array, axis=1)
            
        # Resample if needed
        if sample_rate != sr:
            audio_array = librosa.resample(
                y=audio_array, 
                orig_sr=sample_rate, 
                target_sr=sr
            )
        
        # Normalize
        audio_array = librosa.util.normalize(audio_array)
        
        # Apply filtering exactly as in extract_murmur_features
        nyquist = 0.5 * sr
        low = 20 / nyquist
        high = 400 / nyquist
        b, a = butter(4, [low, high], btype='band')
        audio_array = filtfilt(b, a, audio_array)
        
        high_pass = 1 / nyquist
        b_hp, a_hp = butter(2, high_pass, btype='high')
        audio_array = filtfilt(b_hp, a_hp, audio_array)
        
        # Extract features
        mfccs = librosa.feature.mfcc(y=audio_array, sr=sr, n_mfcc=13)
        spectral_centroid = librosa.feature.spectral_centroid(y=audio_array, sr=sr)
        
        chroma_shape = (12, mfccs.shape[1])
        chroma = np.zeros(chroma_shape)
        
        zero_crossing_rate = librosa.feature.zero_crossing_rate(audio_array)
        spectral_rolloff = librosa.feature.spectral_rolloff(y=audio_array, sr=sr)
        spectral_bandwidth = librosa.feature.spectral_bandwidth(y=audio_array, sr=sr)

        # Stack features
        features = np.vstack([
            mfccs, spectral_centroid, chroma,
            zero_crossing_rate, spectral_rolloff, spectral_bandwidth
        ]).T

        # Normalize
        features = (features - np.mean(features, axis=0)) / (np.std(features, axis=0) + 1e-8)

        # Pad or trim
        if features.shape[0] < max_length:
            pad_width = ((0, max_length - features.shape[0]), (0, 0))
            features = np.pad(features, pad_width, mode='constant')
        else:
            features = features[:max_length, :]
            
        return features
    except Exception as e:
        logger.error(f"Error processing audio bytes for murmur model: {e}")
        return np.zeros((max_length, 29))
    

def preprocess_audio_file(file_path, sr=22050, duration=10.0):
    """
    Load and preprocess audio from a file path.
    Returns the audio signal and sample rate.
    """
    try:
        logger.debug(f"Loading audio file: {file_path}")
        signal, sr = librosa.load(file_path, sr=sr, duration=duration)
        
        # Convert to mono if stereo
        if len(signal.shape) > 1:
            signal = np.mean(signal, axis=1)
            logger.debug("Converted stereo to mono")
        
        # Ensure consistent length
        if len(signal) < sr * duration:
            logger.debug(f"Padding audio from {len(signal)} to {sr * duration} samples")
            signal = np.pad(signal, (0, int(sr * duration) - len(signal)))
        elif len(signal) > sr * duration:
            logger.debug(f"Truncating audio from {len(signal)} to {sr * duration} samples")
            signal = signal[:int(sr * duration)]
            
        logger.debug(f"Audio preprocessed successfully: {len(signal)} samples at {sr}Hz")
        return signal, sr
    except Exception as e:
        logger.error(f"Error loading {file_path}: {e}")
        return None, None

def extract_features(signal, sr):
    """
    Extract audio features for model prediction.
    """
    try:
        logger.debug("Extracting audio features...")
        
        # Extract features exactly as in the training code
        mfccs = librosa.feature.mfcc(y=signal, sr=sr, n_mfcc=13)
        spectral_centroids = librosa.feature.spectral_centroid(y=signal, sr=sr)[0]
        spectral_rolloff = librosa.feature.spectral_rolloff(y=signal, sr=sr)[0]
        zcr = librosa.feature.zero_crossing_rate(signal)[0]
        
        # Combine all features in the same order as training
        features = np.concatenate([
            np.mean(mfccs.T, axis=0),
            [np.mean(spectral_centroids)],
            [np.mean(spectral_rolloff)],
            [np.mean(zcr)]
        ])
        
        logger.debug(f"Features extracted successfully: {len(features)} features")
        logger.debug(f"Feature stats - min: {features.min()}, max: {features.max()}, mean: {features.mean()}")
        
        return features
    except Exception as e:
        logger.error(f"Error extracting features: {e}")
        return None

def preprocess_audio(audio_bytes, sr=22050, duration=10.0):
    """
    Process audio bytes using the identical approach as training.
    """
    try:
        logger.debug("Preprocessing audio from bytes...")
        
        # Convert bytes to numpy array
        audio_array, sample_rate = sf.read(io.BytesIO(audio_bytes))
        logger.debug(f"Audio loaded: {audio_array.shape}, {sample_rate}Hz")
        
        # Convert to mono if stereo
        if len(audio_array.shape) > 1:
            audio_array = np.mean(audio_array, axis=1)
            logger.debug("Converted stereo to mono")
        
        # Resample if needed
        if sample_rate != sr:
            logger.debug(f"Resampling from {sample_rate}Hz to {sr}Hz")
            audio_array = librosa.resample(
                y=audio_array, 
                orig_sr=sample_rate, 
                target_sr=sr
            )
        
        # Apply duration limit
        if len(audio_array) > sr * duration:
            logger.debug(f"Truncating audio from {len(audio_array)} to {int(sr * duration)} samples")
            audio_array = audio_array[:int(sr * duration)]
        
        # Pad if needed - CRITICAL STEP from training
        if len(audio_array) < sr * duration:
            logger.debug(f"Padding audio from {len(audio_array)} to {int(sr * duration)} samples")
            audio_array = np.pad(audio_array, (0, int(sr * duration) - len(audio_array)))
        
        # Extract features
        features = extract_features(audio_array, sr)
        
        # Ensure features are correctly shaped
        features_reshaped = features.reshape(1, -1)
        
        # Scale features using the loaded scaler
        features_scaled = scaler.transform(features_reshaped)
        logger.debug(f"Scaled features - shape: {features_scaled.shape}")
        logger.debug(f"Scaled feature stats - min: {features_scaled.min()}, max: {features_scaled.max()}, mean: {features_scaled.mean()}")
        
        return features_scaled
    except Exception as e:
        logger.error(f"Error in preprocessing: {e}")
        raise

def prepare_data(data_dir, labels):
    """
    Process audio files from directories and prepare feature vectors.
    
    Args:
        data_dir: Base directory containing subdirectories for each label
        labels: List of label names (subdirectory names)
    
    Returns:
        X: Feature matrix
        y: Labels
    """
    processed_features = []
    valid_labels = []
    
    logger.info("\nScanning directories...")
    total_files = sum([len([f for f in os.listdir(os.path.join(data_dir, label)) 
                        if f.endswith(('.wav', '.mp3'))]) 
                    for label in labels if os.path.exists(os.path.join(data_dir, label))])
    logger.info(f"Total files found: {total_files}")

    for label in labels:
        label_dir = os.path.join(data_dir, label)
        if not os.path.exists(label_dir):
            logger.warning(f"Directory not found: {label_dir}")
            continue

        logger.info(f"\nProcessing {label} files...")
        files = [f for f in os.listdir(label_dir) if f.endswith(('.wav', '.mp3'))]
        
        for file in tqdm(files, desc=f"Processing {label}"):
            try:
                file_path = os.path.join(label_dir, file)
                
                # Process for XGBoost
                signal, sr = preprocess_audio_file(file_path)
                if signal is not None and sr is not None:
                    features = extract_features(signal, sr)
                    
                    if features is not None:
                        processed_features.append(features)
                        valid_labels.append(labels.index(label))
                        
            except Exception as e:
                logger.error(f"Error processing {file}: {e}")
                continue

    logger.info("\nProcessing completed!")
    logger.info(f"Successfully processed {len(processed_features)} files")

    if len(processed_features) == 0:
        raise ValueError("No files were successfully processed!")

    # Convert to numpy arrays
    X = np.array(processed_features)
    X = scaler.transform(X)  # Use the loaded scaler
    y = np.array(valid_labels)

    return X, y

# New API Endpoints for ECG Analysis
@app.route('/analyze_ecg', methods=['POST'])
def analyze_ecg():
    try:
        if ecg_model is None or beat_type_map is None:
            return jsonify({'status': 'error', 'error': 'ECG model not loaded'}), 500
            
        if 'ecg_data' not in request.files:
            return jsonify({'status': 'error', 'error': 'Missing ECG data file'}), 400
            
        ecg_file = request.files['ecg_data']
        
        if ecg_file.filename == '':
            return jsonify({'status': 'error', 'error': 'Empty filename provided'}), 400
            
        # Get column names from request
        lead1_column = request.form.get('lead1_column', 'MLII')  # Default to MLII
        lead2_column = request.form.get('lead2_column', 'V5')    # Default to V5
        auto_detect = request.form.get('auto_detect_leads', 'false').lower() == 'true'
        
        # Read CSV file
        try:
            ecg_df = pd.read_csv(ecg_file)
            
            # Print available columns for debugging
            logger.debug(f"Available columns in ECG file: {list(ecg_df.columns)}")
            
            # Clean column names by stripping quotes
            clean_columns = {col: col.strip("'\"") for col in ecg_df.columns}
            ecg_df = ecg_df.rename(columns=clean_columns)
            
            # Also clean the requested column names
            clean_lead1 = lead1_column.strip("'\"")
            clean_lead2 = lead2_column.strip("'\"")
            
            # Auto-detect columns if enabled or columns not found
            if auto_detect or clean_lead1 not in ecg_df.columns or clean_lead2 not in ecg_df.columns:
                logger.info("Attempting to auto-detect ECG lead columns")
                
                # For lead1 (MLII)
                if clean_lead1 not in ecg_df.columns:
                    # Try to find MLII column with different casing or formatting
                    mlii_candidates = [col for col in ecg_df.columns if 'mlii' in col.lower()]
                    if mlii_candidates:
                        clean_lead1 = mlii_candidates[0]
                        logger.info(f"Auto-detected lead1 column: {clean_lead1}")
                
                # For lead2 (V1-V5)
                if clean_lead2 not in ecg_df.columns:
                    # Try to find any V lead column
                    v_lead_pattern = re.compile(r'^v[1-5]$', re.IGNORECASE)
                    v_candidates = [col for col in ecg_df.columns if v_lead_pattern.match(col)]
                    if v_candidates:
                        clean_lead2 = v_candidates[0]
                        logger.info(f"Auto-detected lead2 column: {clean_lead2}")
            
            # Final check if specified columns exist (after cleaning and auto-detection)
            if clean_lead1 not in ecg_df.columns:
                return jsonify({
                    'status': 'error', 
                    'error': f'Column {lead1_column} not found in file and auto-detection failed. Available columns: {list(ecg_df.columns)}'
                }), 400
                
            if clean_lead2 not in ecg_df.columns:
                return jsonify({
                    'status': 'error', 
                    'error': f'Column {lead2_column} not found in file and auto-detection failed. Available columns: {list(ecg_df.columns)}'
                }), 400
            
            # Extract data from the specified columns
            lead1_data = ecg_df[clean_lead1].values
            lead2_data = ecg_df[clean_lead2].values
            
            # Ensure both leads have the same length
            min_length = min(len(lead1_data), len(lead2_data))
            lead1_data = lead1_data[:min_length]
            lead2_data = lead2_data[:min_length]
            
            logger.info(f"ECG data loaded successfully: {min_length} samples from columns {clean_lead1} and {clean_lead2}")
            
        except Exception as e:
            logger.error(f"Error reading ECG data: {e}")
            return jsonify({'status': 'error', 'error': f'Error reading ECG data: {str(e)}'}), 400
        
        # Process the ECG data
        num_predictions = int(request.form.get('num_predictions', 500))
        predictions = predict_ecg_beats(lead1_data, lead2_data, num_predictions=num_predictions)
        
        if predictions is None or len(predictions) == 0:
            return jsonify({'status': 'error', 'error': 'Failed to process ECG data or no predictions generated'}), 500
            
        # Create DataFrame and run arrhythmia detection
        predictions_df = pd.DataFrame(predictions)
        sequence_features = analyze_beat_sequence(predictions_df)
        arrhythmia_results = detect_arrhythmias(sequence_features)
        
        # Calculate summary statistics
        beat_counts = {}
        for pred in predictions:
            beat_type = pred['predicted_beat_type']
            beat_counts[beat_type] = beat_counts.get(beat_type, 0) + 1
            
        rr_intervals = [pred['predicted_rr_interval'] for pred in predictions]
        avg_rr = np.mean(rr_intervals) if rr_intervals else 0
        heart_rate = 60 / avg_rr if avg_rr > 0 else 0
        
        # Determine overall severity
        overall_severity = "NORMAL"
        if any(any(a['severity'] == 'HIGH' for a in r['arrhythmias']) for r in arrhythmia_results):
            overall_severity = "HIGH"
        elif any(any(a['severity'] == 'MEDIUM' for a in r['arrhythmias']) for r in arrhythmia_results):
            overall_severity = "MEDIUM"
        elif any(any(a['severity'] == 'LOW' for a in r['arrhythmias']) for r in arrhythmia_results):
            overall_severity = "LOW"
            
       # Format the response
        response = {
            'status': 'success',
            'summary': {
                'beat_counts': beat_counts,
                'average_heart_rate': float(heart_rate),
                'average_rr_interval': float(avg_rr),
                'rr_interval_variability': float(np.std(rr_intervals)) if rr_intervals else 0,
                'total_beats_analyzed': len(predictions),
                'overall_severity': overall_severity,
                'columns_used': {
                    'lead1': clean_lead1,
                    'lead2': clean_lead2
                }
            },
            'beat_predictions': predictions,
            'arrhythmia_results': []  # Start with empty list
        }

        # Add arrhythmia findings
        for result in arrhythmia_results:
            formatted_arrhythmias = []
            for arrhythmia in result['arrhythmias']:
                formatted_arrhythmias.append({
                    'type': arrhythmia['type'],
                    'confidence': arrhythmia['confidence'],
                    'severity': arrhythmia['severity'],
                    'action': arrhythmia['action'],
                    'description': arrhythmia['description']
                })
            
            response['arrhythmia_results'].append({
                'start_position': result['start_position'],
                'end_position': result['end_position'],
                'arrhythmias': formatted_arrhythmias
            })

        # To help debug
        print(f"Beat predictions count: {len(predictions)}")
        print(f"Arrhythmia results count: {len(arrhythmia_results)}")
        print(f"Formatted arrhythmia results: {len(response['arrhythmia_results'])}")
                
        return jsonify(response)
        
    except Exception as e:
        logger.error(f"Error in ECG analysis: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({'status': 'error', 'error': str(e)}), 500

@app.route('/classify', methods=['POST'])
def classify_heart_sound():
    try:
        if 'audio' not in request.files:
            return jsonify({'status': 'error', 'error': 'No audio file provided'}), 400

        audio_file = request.files['audio']
        if audio_file.filename == '':
            return jsonify({'status': 'error', 'error': 'No selected file'}), 400

        # Read and preprocess using the updated function
        audio_bytes = audio_file.read()
        features = preprocess_audio(audio_bytes)
        
        # Print feature details for debugging
        print(f"Feature shape: {features.shape}")
        print(f"Feature values after scaling: {features.flatten()}")
        
        # Get prediction
        proba = model.predict_proba(features)[0]
        print(f"Raw probabilities: {proba}")
        
        predicted_index = int(np.argmax(proba))
        predicted_label = CLASS_LABELS[predicted_index]
        confidence = float(proba[predicted_index])
        
        print(f"Predicted index: {predicted_index}, Label: {predicted_label}")

        return jsonify({
            'status': 'success',
            'prediction': {
                'class_index': predicted_index,
                'class_label': predicted_label,
                'confidence': confidence,
                'all_probabilities': proba.tolist()
            },
            'audio_info': {
                'filename': audio_file.filename,
                'content_type': audio_file.content_type
            }
        })

    except Exception as e:
        print(f"Error in classification: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({'status': 'error', 'error': str(e)}), 500

@app.route('/debug', methods=['POST'])
def debug_features():
    """
    Debug endpoint to verify feature extraction process
    """
    try:
        if 'audio' not in request.files:
            return jsonify({'status': 'error', 'error': 'No audio file provided'}), 400

        audio_file = request.files['audio']
        audio_bytes = audio_file.read()
        
        # Get unscaled features
        signal, sr = sf.read(io.BytesIO(audio_bytes))
        if len(signal.shape) > 1:
            signal = np.mean(signal, axis=1)
            
        # Resample if needed
        if sr != 22050:
            signal = librosa.resample(y=signal, orig_sr=sr, target_sr=22050)
            sr = 22050
            
        unscaled_features = extract_features(signal, sr)
        
        # Scale features
        scaled_features = scaler.transform(unscaled_features.reshape(1, -1))
        
        # Get model prediction
        proba = model.predict_proba(scaled_features)[0]
        
        return jsonify({
            'status': 'success',
            'feature_stats': {
                'unscaled_features': unscaled_features.tolist(),
                'unscaled_min': float(np.min(unscaled_features)),
                'unscaled_max': float(np.max(unscaled_features)),
                'unscaled_mean': float(np.mean(unscaled_features)),
                'scaled_features': scaled_features.flatten().tolist(),
                'scaled_min': float(np.min(scaled_features)),
                'scaled_max': float(np.max(scaled_features)),
                'scaled_mean': float(np.mean(scaled_features)),
            },
            'prediction': {
                'probabilities': proba.tolist(),
                'predicted_class': int(np.argmax(proba)),
                'predicted_label': CLASS_LABELS[int(np.argmax(proba))],
            }
        })
    except Exception as e:
        logger.error(f"Debug error: {e}")
        return jsonify({'status': 'error', 'error': str(e)}), 500

@app.route('/predict_murmur_characteristics', methods=['POST'])
def predict_murmur_characteristics_route():
    """
    Endpoint for predicting murmur characteristics using 4 audio files.
    Expects 4 audio files with keys: 'AV', 'PV', 'TV', 'MV'
    Optionally accepts 'original_locations' in form data.
    """
    try:
        if murmur_model is None or murmur_label_encoders is None:
            return jsonify({'status': 'error', 'error': 'Murmur model not loaded'}), 500
            
        # Check for required files
        required_locations = ['AV', 'PV', 'TV', 'MV']
        missing_locations = [loc for loc in required_locations if loc not in request.files]
        
        if missing_locations:
            return jsonify({
                'status': 'error', 
                'error': f'Missing audio files for locations: {", ".join(missing_locations)}'
            }), 400
            
        # Process each audio file
        features = []
        for loc in required_locations:
            audio_file = request.files[loc]
            audio_bytes = audio_file.read()
            feat = process_murmur_audio_bytes(audio_bytes)
            features.append(feat)
            
        # Combine features
        patient_features = np.concatenate(features, axis=1)
        logger.debug(f"Combined feature shape: {patient_features.shape}")
        
        # Add batch dimension
        X = np.expand_dims(patient_features, axis=0)
        
        # Make prediction
        predictions = murmur_model.predict(X)
        
        # Process results
        results = {}
        for i, (label_name, encoder) in enumerate(murmur_label_encoders.items()):
            pred_idx = np.argmax(predictions[i][0])
            pred_class = encoder.classes_[pred_idx]
            pred_prob = float(predictions[i][0][pred_idx])
            
            # For murmur locations, include original & simplified versions if provided
            original_locations = request.form.get('original_locations', None)
            if label_name == 'Murmur_locations' and original_locations:
                results[label_name] = {
                    'prediction': pred_class,
                    'original_format': original_locations,
                    'simplified_format': simplify_murmur_location(original_locations),
                    'probability': pred_prob,
                    'all_probs': {
                        cls: float(predictions[i][0][j])
                        for j, cls in enumerate(encoder.classes_)
                    }
                }
            else:
                results[label_name] = {
                    'prediction': pred_class,
                    'probability': pred_prob,
                    'all_probs': {
                        cls: float(predictions[i][0][j])
                        for j, cls in enumerate(encoder.classes_)
                    }
                }
                
        return jsonify({
            'status': 'success',
            'murmur_characteristics': results
        })
        
    except Exception as e:
        logger.error(f"Error predicting murmur characteristics: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({'status': 'error', 'error': str(e)}), 500

@app.route('/batch_process_murmur', methods=['POST'])
def batch_process_murmur_route():
    """
    Process a directory of patient recordings for murmur characteristics prediction.
    
    Expects JSON with:
    {
        "data_dir": "/path/to/data",
        "patient_ids": ["1234", "5678"],  # Optional, process all if not provided
        "original_locations": {
            "1234": "AV+MV", 
            "5678": "PV+TV"
        }  # Optional mapping of patient IDs to original location strings
    }
    
    Assumes files are named: {patient_id}_{location}.wav
    Where location is one of: AV, PV, TV, MV
    """
    try:
        if murmur_model is None or murmur_label_encoders is None:
            return jsonify({'status': 'error', 'error': 'Murmur model not loaded'}), 500
            
        data = request.json
        if not data or 'data_dir' not in data:
            return jsonify({'status': 'error', 'error': 'Missing required parameter: data_dir'}), 400
            
        data_dir = data['data_dir']
        patient_ids = data.get('patient_ids', None)
        original_locations = data.get('original_locations', {})
        
        # Find all patient IDs if not provided
        if patient_ids is None:
            # Get unique patient IDs from filenames
            all_files = [f for f in os.listdir(data_dir) if f.endswith(('.wav', '.mp3'))]
            patient_ids = set()
            for filename in all_files:
                parts = filename.split('_')
                if len(parts) >= 2:
                    patient_ids.add(parts[0])
            patient_ids = list(patient_ids)
            
        logger.info(f"Processing {len(patient_ids)} patients for murmur characteristics")
        
        results = {}
        for patient_id in patient_ids:
            try:
                # Collect audio files for this patient
                audio_files = {}
                for loc in ['AV', 'PV', 'TV', 'MV']:
                    file_path = os.path.join(data_dir, f"{patient_id}_{loc}.wav")
                    if os.path.exists(file_path):
                        audio_files[loc] = file_path
                    else:
                        # Try with .mp3 extension
                        file_path = os.path.join(data_dir, f"{patient_id}_{loc}.mp3")
                        if os.path.exists(file_path):
                            audio_files[loc] = file_path
                
                # Skip if we don't have all 4 recordings
                if len(audio_files) < 4:
                    logger.warning(f"Patient {patient_id} missing recordings. Found: {list(audio_files.keys())}")
                    continue
                    
                # Extract features for each location
                features = []
                for loc in ['AV', 'PV', 'TV', 'MV']:
                    feat = extract_murmur_features(audio_files[loc])
                    features.append(feat)
                
                # Combine features
                patient_features = np.concatenate(features, axis=1)
                
                # Add batch dimension
                X = np.expand_dims(patient_features, axis=0)
                
                # Make prediction
                predictions = murmur_model.predict(X)
                
                # Process results
                patient_results = {}
                for i, (label_name, encoder) in enumerate(murmur_label_encoders.items()):
                    pred_idx = np.argmax(predictions[i][0])
                    pred_class = encoder.classes_[pred_idx]
                    pred_prob = float(predictions[i][0][pred_idx])
                    
                    # For murmur locations, include original & simplified versions if provided
                    if label_name == 'Murmur_locations' and patient_id in original_locations:
                        original_loc = original_locations[patient_id]
                        patient_results[label_name] = {
                            'prediction': pred_class,
                            'original_format': original_loc,
                            'simplified_format': simplify_murmur_location(original_loc),
                            'probability': pred_prob
                        }
                    else:
                        patient_results[label_name] = {
                            'prediction': pred_class,
                            'probability': pred_prob
                        }
                
                results[patient_id] = patient_results
                
            except Exception as e:
                logger.error(f"Error processing patient {patient_id}: {e}")
                results[patient_id] = {'error': str(e)}
        
        return jsonify({
            'status': 'success',
            'processed_patients': len(results),
            'predictions': results
        })
        
    except Exception as e:
        logger.error(f"Error in batch murmur processing: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({'status': 'error', 'error': str(e)}), 500





if __name__ == '__main__':
    app.run(debug=True, host='192.168.1.4', port=5000)