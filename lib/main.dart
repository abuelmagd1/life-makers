import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'life_makers_app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://bjrvlqfubyploikuvrnk.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJqcnZscWZ1YnlwbG9pa3V2cm5rIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzc4MjAwMjMsImV4cCI6MjA5MzM5NjAyM30.V3phVa3FUwbs3gKyeSTCCP-GBnlHKhJ3rVlFzhCUB6M',
  );
  runApp(const LifeMakersApp());
}
