
import os
import numpy as np
import librosa
import pickle
import tensorflow as tf
from tensorflow.keras.models import load_model

def simplify_murmur_location(location_str):
    """
    Simplify murmur location combinations into more manageable categories.
    
    Args:
        location_str: String of valve locations (e.g., 'AV+MV+TV')
        
    Returns:
        Simplified category string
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

def extract_audio_features(file_path, sr=22050, max_length=200):
    try:
        y, sr = librosa.load(file_path, sr=sr)
        y = librosa.util.normalize(y)
        
        # Extract features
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
        return features
    except Exception as e:
        print(f"Error processing {file_path}: {str(e)}")
        return np.zeros((max_length, 29))

def predict_murmur_characteristics(model_path, encoder_path, audio_files, original_locations=None):
    # Load model
    model = load_model(model_path)

    # Load label encoders
    with open(encoder_path, 'rb') as f:
        label_encoders = pickle.load(f)

    # Process audio files for each location
    features = []
    for loc in ['AV', 'PV', 'TV', 'MV']:
        if loc in audio_files:
            feat = extract_audio_features(audio_files[loc])
            features.append(feat)
        else:
            features.append(np.zeros((200, 29)))

    # Combine features
    patient_features = np.concatenate(features, axis=1)

    # Add batch dimension
    X = np.expand_dims(patient_features, axis=0)

    # Make prediction
    predictions = model.predict(X)

    # Process results
    results = {}
    for i, (label_name, encoder) in enumerate(label_encoders.items()):
        pred_idx = np.argmax(predictions[i][0])
        pred_class = encoder.classes_[pred_idx]
        pred_prob = float(predictions[i][0][pred_idx])
        
        # For murmur locations, include original & simplified versions if provided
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

    return results

# Example usage:
# audio_files = {
#     'AV': 'path/to/av_recording.wav',
#     'PV': 'path/to/pv_recording.wav',
#     'TV': 'path/to/tv_recording.wav',
#     'MV': 'path/to/mv_recording.wav',
# }
# results = predict_murmur_characteristics('final_model.h5', 'label_encoders.pkl', audio_files, 'AV+MV+TV')
