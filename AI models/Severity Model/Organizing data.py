import os
import shutil
from tqdm import tqdm

# Define the directory containing the audio files and the target directory
source_directory = "Severity_training_data"  # Replace with the actual path to your audio files
target_directory = "Organized_Patients_final"

# Ensure the target directory exists
os.makedirs(target_directory, exist_ok=True)

# Get a list of all .wav files in the source directory
wav_files = [f for f in os.listdir(source_directory) if f.endswith(".wav")]

# Use tqdm to show the progress bar
for filename in tqdm(wav_files, desc="Organizing audio files"):
    # Extract the patient ID and location from the filename
    patient_id, location = filename.split("_")[0], filename.split("_")[-1]
    location = location.split(".")[0]

    # Create a directory for the patient if it doesn't exist
    patient_folder = os.path.join(target_directory, patient_id)
    os.makedirs(patient_folder, exist_ok=True)

    # Move or copy the audio file to the patient's folder
    source_file_path = os.path.join(source_directory, filename)
    target_file_path = os.path.join(patient_folder, filename)
    shutil.copy(source_file_path, target_file_path)  # Use shutil.copy if you want to copy instead

print("Audio files have been organized successfully.")
