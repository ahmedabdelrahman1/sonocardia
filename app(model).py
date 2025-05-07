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