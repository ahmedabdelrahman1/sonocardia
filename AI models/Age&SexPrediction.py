# Logistic Regression for Sex Prediction
    log_reg_sex = LogisticRegression(max_iter=1000)
    log_reg_sex.fit(X_train, y_sex_train)
    y_pred_sex = log_reg_sex.predict(X_test)

    # Accuracy for Sex Prediction
    accuracy_sex = accuracy_score(y_sex_test, y_pred_sex)
    print(f"Accuracy for Sex Prediction: {accuracy_sex:.2f}")

    # Linear Regression for Age Prediction
    lin_reg_age = LinearRegression()
    lin_reg_age.fit(X_train, y_age_train)
    y_pred_age = lin_reg_age.predict(X_test)

    # Mean Squared Error (MSE) for Age Prediction
    mse_age = mean_squared_error(y_age_test, y_pred_age)
    r2_age = r2_score(y_age_test, y_pred_age)

    print(f"Mean Squared Error (MSE) for Age Prediction: {mse_age:.2f}")
    print(f"R-squared (R²) for Age Prediction: {r2_age:.2f}")

    # Define accuracy for age prediction (within a threshold of ±5 years)
    age_accuracy = np.mean(np.abs(y_pred_age - y_age_test) <= 5)
    print(f"Accuracy for Age Prediction (±5 years): {age_accuracy:.2f}")

    # Optionally, you can also use the following to check the results in detail:
    from sklearn.metrics import classification_report

    # Sex Classification Report
    print("\nLogistic Regression Sex Prediction Report:")
    print(classification_report(y_sex_test, y_pred_sex))

    # Age Regression Summary (using Linear Regression)
    print("\nLinear Regression Age Prediction Report:")
    print(f"R-squared: {r2_age:.2f}")
    print(f"Mean Squared Error: {mse_age:.2f}")
else:
    print("Error: The number of ECGs, age labels, and sex labels do not match.")