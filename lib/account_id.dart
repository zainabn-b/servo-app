/// Formats database-assigned account numbers without truncating values.
String formatAccountId(int? value) => value == null ? 'Not assigned' : value.toString().padLeft(4, '0');
