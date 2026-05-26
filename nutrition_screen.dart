import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NutritionScreen extends StatefulWidget {
  final Map<String, dynamic> nutritionData;
  final Uint8List scannedImageBytes;

  const NutritionScreen({
    super.key,
    required this.nutritionData,
    required this.scannedImageBytes,
  });

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  bool _isSaving = false;
  bool _hasSaved = false;

  // Real-time Cloud Firestore save + Transaction-Like batch writes
  Future<void> _saveRecordToFirestore() async {
    final User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      _showSnackbarError('Failed to access active secure user account.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final String uid = currentUser.uid;
      final String scanId = DateTime.now().millisecondsSinceEpoch.toString();
      final String dateStr = DateTime.now().toIso8601String().substring(0, 10); // "YYYY-MM-DD"

      final String foodName = nutritionData['foodName'] ?? 'Analyzed Food Scan';
      final double calories = (nutritionData['calories'] ?? 0.0).toDouble();
      final double protein = (nutritionData['protein'] ?? 0.0).toDouble();
      final double carbs = (nutritionData['carbohydrates'] ?? 0.0).toDouble();
      final double fats = (nutritionData['fats'] ?? 0.0).toDouble();
      final double sugar = (nutritionData['sugar'] ?? 0.0).toDouble();

      final WriteBatch batch = _firestore.batch();

      // Write 1: Log detailed scan event
      final DocumentReference scanRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('scanned_foods')
          .doc(scanId);

      batch.set(scanRef, {
        'scanId': scanId,
        'title': foodName,
        'calories': calories,
        'protein': protein,
        'carbohydrates': carbs,
        'fats': fats,
        'sugar': sugar,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Write 2: Update daily calculated sum aggregates atomically
      final DocumentReference dailyLogRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('daily_calorie_logs')
          .doc(dateStr);

      batch.set(dailyLogRef, {
        'date': dateStr,
        'totalCalories': FieldValue.increment(calories),
        'totalProtein': FieldValue.increment(protein),
        'totalCarbs': FieldValue.increment(carbs),
        'totalFats': FieldValue.increment(fats),
        'totalSugar': FieldValue.increment(sugar),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await batch.commit();

      setState(() {
        _hasSaved = true;
      });

      _showSnackbarSuccess('Nutritional records stored successfully!');
    } catch (e) {
      _showSnackbarError('Cloud Firestore transaction failed: $e');
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  void _showSnackbarError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red.shade800),
    );
  }

  void _showSnackbarSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.teal.shade700),
    );
  }

  Widget _buildFieldCard(String label, String value, Color color) {
    return Card(
      elevation: 2,
      child: ListTile(
        leading: Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        trailing: Text(value, style: const TextStyle(fontSize: 16, fontFamily: 'monospace')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String foodName = widget.nutritionData['foodName'] ?? 'No Description';
    final double calories = (widget.nutritionData['calories'] ?? 0.0).toDouble();
    final double protein = (widget.nutritionData['protein'] ?? 0.0).toDouble();
    final double carbs = (widget.nutritionData['carbohydrates'] ?? 0.0).toDouble();
    final double fats = (widget.nutritionData['fats'] ?? 0.0).toDouble();
    final double sugar = (widget.nutritionData['sugar'] ?? 0.0).toDouble();

    return Scaffold(
      appBar: AppBar(title: const Text('Nutrient Extraction Output')),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(widget.scannedImageBytes, height: 200, fit: BoxFit.cover),
              ),
              const SizedBox(height: 16),
              Text(foodName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const Divider(),
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Colors.teal, Colors.tealAccent]),
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text('ESTIMATED ENERGY COUNT', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    Text('${calories.toStringAsFixed(0)} kcal', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildFieldCard('Protein', '${protein.toStringAsFixed(1)} g', Colors.redAccent),
              _buildFieldCard('Carbs', '${carbs.toStringAsFixed(1)} g', Colors.orangeAccent),
              _buildFieldCard('Fats', '${fats.toStringAsFixed(1)} g', Colors.amberAccent),
              _buildFieldCard('Sugar', '${sugar.toStringAsFixed(1)} g', Colors.pinkAccent),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: (_isSaving || _hasSaved) ? null : _saveRecordToFirestore,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 54),
                  backgroundColor: _hasSaved ? Colors.grey : Colors.teal,
                ),
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(_hasSaved ? 'Saved in Daily Metrics Log' : 'Save To Firestore Log'),
              )
            ],
          ),
        ),
      ),
    );
  }
}