import 'package:flutter/material.dart';

const kPurple = Color(0xFF6D3AE0);
const kSoft = Color(0xFFF1ECFD);
const kText = Color(0xFF1F1B2E);
const kGrey = Color(0xFF8A869A);

Color prioColor(String p) => p == 'High' ? const Color(0xFFE5484D) : p == 'Medium' ? const Color(0xFFF59E0B) : const Color(0xFF2EA66B);
Color statusColor(String s) => s == 'Completed' ? const Color(0xFF2EA66B) : s == 'In progress' ? kPurple : const Color(0xFF3B82F6);

/// Allowed task categories (same list as the server: GET /api/meta)
const kCategories = ['Design', 'Development', 'Marketing'];
