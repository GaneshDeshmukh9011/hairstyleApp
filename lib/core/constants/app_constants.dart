class AppRoles {
  static const owner = 'owner';
  static const customer = 'customer';
}

class AppStatus {
  static const pending = 'pending';
  static const confirmed = 'confirmed';
  static const completed = 'completed';
  static const cancelled = 'cancelled';
  static const rejected = 'rejected';
  static const all = [pending, confirmed, completed, cancelled, rejected];

  /// Actions the owner may take on an appointment in a given status.
  static List<String> actionsFor(String status) {
    switch (status) {
      case pending:
        return ['confirm', 'reject', 'reschedule'];
      case confirmed:
        return ['complete', 'cancel', 'reschedule'];
      case completed:
        return ['bill'];
      default:
        return [];
    }
  }
}

const int kTrialDays = 14;
const int kDefaultMonthly = 1800;
const int kDefaultYearly = 18000;

const kPaymentMethods = ['Cash', 'UPI', 'Card', 'Other'];
const kExpenseCategories = [
  'Electricity',
  'Rent',
  'Staff salary',
  'Products',
  'Other'
];
const kOfferCategories = [
  'Sunday Special',
  'Birthday',
  'Festival',
  'Weekday',
  'Other'
];
const kOfferTypes = ['percent', 'flat', 'fixedPrice'];
const kWeekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
