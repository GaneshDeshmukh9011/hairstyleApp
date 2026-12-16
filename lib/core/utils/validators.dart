class Validators {
  static String? required(String? v, [String field = 'This field']) {
    if (v == null || v.trim().isEmpty) return '$field is required';
    return null;
  }

  static String? email(String? v) {
    final r = required(v, 'Email');
    if (r != null) return r;
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim());
    return ok ? null : 'Enter a valid email address';
  }

  static String? phone(String? v) {
    final r = required(v, 'Mobile number');
    if (r != null) return r;
    final ok = RegExp(r'^[6-9]\d{9}$').hasMatch(v!.trim());
    return ok ? null : 'Enter a valid 10-digit mobile number';
  }

  static String? password(String? v) {
    final r = required(v, 'Password');
    if (r != null) return r;
    return v!.length >= 6 ? null : 'Password must be at least 6 characters';
  }

  static String? amount(String? v, [String field = 'Amount']) {
    final r = required(v, field);
    if (r != null) return r;
    final n = double.tryParse(v!.trim());
    if (n == null) return 'Enter a valid number';
    if (n < 0) return '$field cannot be negative';
    return null;
  }
}
