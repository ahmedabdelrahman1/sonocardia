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
