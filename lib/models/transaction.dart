import 'package:flutter/material.dart';

class Transaction {
  final String id;
  final double amount;
  final String description;
  final DateTime date;
  final String status;
  final double? balanceAfter;

  Transaction({
    required this.id,
    required this.amount,
    required this.description,
    required this.date,
    required this.status,
    this.balanceAfter,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) {
    final dynamic rawDate = json['date'] ?? json['created_at'] ?? json['timestamp'] ?? json['time'];
    final DateTime parsedDate = _parseTransactionDate(rawDate);

    final dynamic balanceAfterRaw = json['balance_after'] ?? json['balanceAfter'];
    final double? balanceAfter = balanceAfterRaw == null
        ? null
        : (balanceAfterRaw is num)
            ? balanceAfterRaw.toDouble()
            : double.tryParse(balanceAfterRaw.toString());

    return Transaction(
      id: json['id']?.toString() ?? '',
      amount: (json['amount'] is num)
          ? (json['amount'] as num).toDouble()
          : double.tryParse(json['amount']?.toString() ?? '0') ?? 0.0,
      description: json['description']?.toString() ?? '',
      date: parsedDate,
      status: json['status']?.toString() ?? 'completed',
      balanceAfter: balanceAfter,
    );
  }
}

// Parses various date formats commonly returned by backends:
// - ISO 8601 strings (with or without timezone suffix)
// - epoch seconds or milliseconds (int/double)
// - null or unparseable values fallback to DateTime.now()
DateTime _parseTransactionDate(dynamic raw) {
  try {
    if (raw == null) {
      return DateTime.now();
    }

    // Numeric timestamps
    if (raw is num) {
      // Heuristic: > 10^12 => milliseconds; > 10^9 => seconds
      final int value = raw.toInt();
      if (value > 1000000000000) {
        // Milliseconds since epoch - assume UTC and convert to local
        return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true).toLocal();
      } else if (value > 1000000000) {
        // Seconds since epoch - assume UTC and convert to local
        return DateTime.fromMillisecondsSinceEpoch(value * 1000, isUtc: true).toLocal();
      } else {
        // Very small numbers aren't valid timestamps; fallback
        return DateTime.now();
      }
    }

    // String timestamps
    final String s = raw.toString().trim();
    if (s.isEmpty) return DateTime.now();

    // Try direct ISO 8601 parse (handles Z/offset -> UTC automatically)
    final dt = DateTime.tryParse(s);
    if (dt != null) {
      // If the parsed datetime is UTC, convert to local; otherwise assume it's already local
      return dt.toLocal();
    }

    // Fallbacks: try to normalize common formats
    // e.g., "2025-09-09 12:34:56" (no timezone)
    // Normalize space-separated datetime to ISO-like format
    final normalized = s.replaceAll(' ', 'T');
    final dt2 = DateTime.tryParse(normalized);
    if (dt2 != null) {
      // Assume naive times are in local timezone to avoid timezone drift
      return dt2.toLocal();
    }

    // Last resort - return current time
    return DateTime.now();
  } catch (_) {
    return DateTime.now();
  }
}
