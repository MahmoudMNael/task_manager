class Validators {
  // Email validation - FCI format: studentID@stud.fci-cu.edu.eg
  static String? validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Email is required';
    }

    final emailRegex = RegExp(r'^\d+@stud\.fci-cu\.edu\.eg$');
    if (!emailRegex.hasMatch(value)) {
      return 'Email must follow FCI format: studentID@stud.fci-cu.edu.eg';
    }

    return null;
  }

  // Extract student ID from email
  static String? extractStudentIdFromEmail(String email) {
    try {
      return email.split('@')[0];
    } catch (e) {
      return null;
    }
  }

  // Student ID validation
  static String? validateStudentId(String? value) {
    if (value == null || value.isEmpty) {
      return 'Student ID is required';
    }

    if (!RegExp(r'^\d+$').hasMatch(value)) {
      return 'Student ID must contain only numbers';
    }

    return null;
  }

  // Full Name validation
  static String? validateFullName(String? value) {
    if (value == null || value.isEmpty) {
      return 'Full name is required';
    }

    if (value.trim().length < 2) {
      return 'Full name must be at least 2 characters';
    }

    if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value)) {
      return 'Full name can only contain letters and spaces';
    }

    return null;
  }

  // Password validation - at least 8 characters and at least 1 number
  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }

    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }

    if (!RegExp(r'\d').hasMatch(value)) {
      return 'Password must contain at least one number';
    }

    return null;
  }

  // Confirm Password validation
  static String? validateConfirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) {
      return 'Confirm password is required';
    }

    if (value != password) {
      return 'Passwords do not match';
    }

    return null;
  }

  // Email and Student ID matching
  static String? validateEmailAndStudentIdMatch(
    String email,
    String studentId,
  ) {
    final extractedId = extractStudentIdFromEmail(email);
    if (extractedId != studentId) {
      return 'Student ID does not match the ID in email';
    }
    return null;
  }
}
