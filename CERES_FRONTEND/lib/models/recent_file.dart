// lib/models/recent_file.dart
//
// ⚠️  Lista demo removida. A classe RecentFile está mantida para uso futuro
// quando o backend suportar o endpoint de alertas.

import 'package:flutter/material.dart';

class RecentFile {
  final String? icon, title, date, size;
  final Color? color;

  RecentFile({this.icon, this.title, this.date, this.size, this.color});
}
