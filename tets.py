import serial
import wave
import numpy as np

# Setup Serial Connection
ser = serial.Serial('COM9', 115200)  # Change 'COM5' to your ESP32 port

# WAV File Setup
sample_rate = 8000  # 8kHz sample rate
wav_file = wave.open("max9814_audio.wav", "w")
wav_file.setnchannels(1)  # Mono
wav_file.setsampwidth(2)  # 16-bit samples
wav_file.setframerate(sample_rate)

audio_data = []

try:
    print("Recording audio... Press Ctrl+C to stop.")
    while True:
        line = ser.readline().decode('utf-8').strip()
        try:
            sample = int(line)  # Read sample from ESP32
            sample = int((sample - 2048) * 16)  # Convert 12-bit ADC (0-4095) to 16-bit (-32768 to 32767)
            audio_data.append(sample)
        except ValueError:
            continue  # Ignore invalid data

except KeyboardInterrupt:
    print("\nSaving audio...")
    ser.close()

    # Convert list to numpy array and save as WAV
    audio_array = np.array(audio_data, dtype=np.int16)
    wav_file.writeframes(audio_array.tobytes())
    wav_file.close()

    print("Audio saved as max9814_audio.wav! 🎤🎶")

