// ============================================================
//  ServO — Demo Data (no backend required)
// ============================================================

import 'package:flutter/material.dart';

// ── Service categories ──────────────────────────────────────
class ServiceCategory {
  final String name;
  final IconData icon;
  final Color color;
  final String description;

  const ServiceCategory({
    required this.name,
    required this.icon,
    required this.color,
    required this.description,
  });
}

const List<ServiceCategory> demoCategories = [
  ServiceCategory(
    name: 'Electrician',
    icon: Icons.electrical_services,
    color: Color(0xFF2563EB),
    description: 'Wiring, installations, and electrical repairs',
  ),
  ServiceCategory(
    name: 'Plumber',
    icon: Icons.plumbing,
    color: Color(0xFF1D4ED8),
    description: 'Leak fixes, pipe work, and drainage solutions',
  ),
  ServiceCategory(
    name: 'AC Repair',
    icon: Icons.ac_unit,
    color: Color(0xFF142B55),
    description: 'AC servicing, gas refill, and cooling repair',
  ),
  ServiceCategory(
    name: 'Home Cleaning',
    icon: Icons.cleaning_services,
    color: Color(0xFF1769E8),
    description: 'Deep cleaning, dusting, and sanitization',
  ),
  ServiceCategory(
    name: 'Appliance Repair',
    icon: Icons.kitchen,
    color: Color(0xFF3B82F6),
    description: 'Fridge, washing machine, and appliance fixes',
  ),
  ServiceCategory(
    name: 'Painter',
    icon: Icons.format_paint,
    color: Color(0xFF3B82F6),
    description: 'Interior and exterior painting services',
  ),
  ServiceCategory(
    name: 'Carpenter',
    icon: Icons.handyman,
    color: Color(0xFF1E5ACB),
    description: 'Furniture making, door repairs, custom shelves',
  ),
  ServiceCategory(
    name: 'General Maintenance',
    icon: Icons.build_circle,
    color: Color(0xFF142B55),
    description: 'General home repair and maintenance tasks',
  ),
];

// ── Technician model ─────────────────────────────────────────
class DemoTechnician {
  final String id;
  final String name;
  final String category;
  final double rating;
  final int completedJobs;
  final String experience;
  final String phone;
  final String location;
  final String bio;
  final double pricePerHour;
  final IconData icon;
  final Color avatarColor;

  const DemoTechnician({
    required this.id,
    required this.name,
    required this.category,
    required this.rating,
    required this.completedJobs,
    required this.experience,
    required this.phone,
    required this.location,
    required this.bio,
    required this.pricePerHour,
    required this.icon,
    required this.avatarColor,
  });
}

final List<DemoTechnician> demoTechnicians = [
  DemoTechnician(
    id: 't1',
    name: 'James Wilson',
    category: 'Electrician',
    rating: 4.8,
    completedJobs: 124,
    experience: '5 years',
    phone: '+1 212 555 0141',
    location: 'New York, USA',
    bio:
        'Expert electrician specializing in residential wiring, fault detection, and panel upgrades.',
    pricePerHour: 45,
    icon: Icons.electrical_services,
    avatarColor: Color(0xFF2563EB),
  ),
  DemoTechnician(
    id: 't2',
    name: 'Oliver Smith',
    category: 'Plumber',
    rating: 4.6,
    completedJobs: 98,
    experience: '4 years',
    phone: '+1 212 555 0142',
    location: 'New York, USA',
    bio:
        'Skilled plumber with expertise in leak repair, drainage cleaning, and pipe installations.',
    pricePerHour: 50,
    icon: Icons.plumbing,
    avatarColor: Color(0xFF1D4ED8),
  ),
  DemoTechnician(
    id: 't3',
    name: 'Daniel Miller',
    category: 'AC Repair',
    rating: 4.9,
    completedJobs: 215,
    experience: '7 years',
    phone: '+1 212 555 0143',
    location: 'New York, USA',
    bio:
        'Certified AC technician. Handles servicing, gas refilling, and inverter AC repairs.',
    pricePerHour: 70,
    icon: Icons.ac_unit,
    avatarColor: Color(0xFF142B55),
  ),
  DemoTechnician(
    id: 't4',
    name: 'Michael Anderson',
    category: 'Appliance Repair',
    rating: 4.5,
    completedJobs: 87,
    experience: '3 years',
    phone: '+1 212 555 0144',
    location: 'New York, USA',
    bio:
        'Appliance repair expert covering refrigerators, washing machines, and microwaves.',
    pricePerHour: 55,
    icon: Icons.kitchen,
    avatarColor: Color(0xFF3B82F6),
  ),
  DemoTechnician(
    id: 't5',
    name: 'Ethan Thomas',
    category: 'Carpenter',
    rating: 4.7,
    completedJobs: 143,
    experience: '6 years',
    phone: '+1 212 555 0145',
    location: 'New York, USA',
    bio:
        'Professional carpenter for custom furniture, wooden shelves, and door repairs.',
    pricePerHour: 60,
    icon: Icons.handyman,
    avatarColor: Color(0xFF1E5ACB),
  ),
  DemoTechnician(
    id: 't6',
    name: 'Noah Bennett',
    category: 'Home Cleaning',
    rating: 4.4,
    completedJobs: 62,
    experience: '2 years',
    phone: '+1 212 555 0146',
    location: 'New York, USA',
    bio:
        'Home cleaning specialist offering deep cleaning and post-construction cleaning.',
    pricePerHour: 40,
    icon: Icons.cleaning_services,
    avatarColor: Color(0xFF1769E8),
  ),
  DemoTechnician(
    id: 't7',
    name: 'William Taylor',
    category: 'Painter',
    rating: 4.6,
    completedJobs: 111,
    experience: '5 years',
    phone: '+1 212 555 0147',
    location: 'New York, USA',
    bio:
        'Experienced painter for interior and exterior walls, textures, and wallpapers.',
    pricePerHour: 50,
    icon: Icons.format_paint,
    avatarColor: Color(0xFF3B82F6),
  ),
  DemoTechnician(
    id: 't8',
    name: 'Benjamin Clark',
    category: 'General Maintenance',
    rating: 4.3,
    completedJobs: 54,
    experience: '3 years',
    phone: '+1 212 555 0148',
    location: 'New York, USA',
    bio:
        'General maintenance technician handling miscellaneous home repair and upkeep tasks.',
    pricePerHour: 45,
    icon: Icons.build_circle,
    avatarColor: Color(0xFF142B55),
  ),
];

// ── Booking model ────────────────────────────────────────────
enum BookingStatus { pending, accepted, inProgress, completed, cancelled }

class DemoBooking {
  final String id;
  final String technicianId;
  final String technicianName;
  final String category;
  final String service;
  final String date;
  final String time;
  final String address;
  final double price;
  BookingStatus status;
  final String customerName;
  final String customerPhone;
  final String? customerId;

  DemoBooking({
    required this.id,
    required this.technicianId,
    required this.technicianName,
    required this.category,
    required this.service,
    required this.date,
    required this.time,
    required this.address,
    required this.price,
    required this.status,
    required this.customerName,
    required this.customerPhone,
    this.customerId,
  });
}

// Global in-memory bookings list (persists for current session)
final List<DemoBooking> sessionBookings = [
  DemoBooking(
    id: 'b001',
    technicianId: 't1',
    technicianName: 'James Wilson',
    category: 'Electrician',
    service: 'Fan & Light Installation',
    date: '2026-12-10',
    time: '10:00 AM',
    address: '350 Fifth Avenue, New York, NY',
    price: 85,
    status: BookingStatus.accepted,
    customerName: 'Emma Wilson',
    customerPhone: '+1 212 555 0100',
  ),
  DemoBooking(
    id: 'b002',
    technicianId: 't3',
    technicianName: 'Daniel Miller',
    category: 'AC Repair',
    service: 'AC Gas Refill & Service',
    date: '2026-12-08',
    time: '02:00 PM',
    address: '48 Madison Avenue, New York, NY',
    price: 120,
    status: BookingStatus.completed,
    customerName: 'Emma Wilson',
    customerPhone: '+1 212 555 0100',
  ),
];

// Technician demo — incoming requests
final List<DemoBooking> technicianIncomingRequests = [
  DemoBooking(
    id: 'r001',
    technicianId: 't1',
    technicianName: 'James Wilson',
    category: 'Electrician',
    service: 'Wiring Repair',
    date: '2026-12-12',
    time: '09:00 AM',
    address: '120 Park Avenue, New York, NY',
    price: 75,
    status: BookingStatus.pending,
    customerName: 'Olivia Carter',
    customerPhone: '+1 212 555 0101',
  ),
  DemoBooking(
    id: 'r002',
    technicianId: 't1',
    technicianName: 'James Wilson',
    category: 'Electrician',
    service: 'New Socket Installation',
    date: '2026-12-13',
    time: '11:00 AM',
    address: '75 Broadway, New York, NY',
    price: 55,
    status: BookingStatus.pending,
    customerName: 'Noah Bennett',
    customerPhone: '+1 212 555 0102',
  ),
];

String bookingStatusLabel(BookingStatus status) {
  switch (status) {
    case BookingStatus.pending:
      return 'Pending';
    case BookingStatus.accepted:
      return 'Accepted';
    case BookingStatus.inProgress:
      return 'In Progress';
    case BookingStatus.completed:
      return 'Completed';
    case BookingStatus.cancelled:
      return 'Cancelled';
  }
}

Color bookingStatusColor(BookingStatus status) {
  switch (status) {
    case BookingStatus.pending:
      return Colors.orange;
    case BookingStatus.accepted:
      return const Color(0xFF1769E8);
    case BookingStatus.inProgress:
      return Colors.blue;
    case BookingStatus.completed:
      return Colors.green;
    case BookingStatus.cancelled:
      return Colors.red;
  }
}
