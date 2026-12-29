import 'package:flutter/material.dart';
import 'package:veritas/core/network/dio_client.dart';
import 'package:veritas/core/theme/verdict_colors.dart';

class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  final _textController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  Future<void> _submitVerification() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = "Please enter text to verify.");
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final dioClient = DioClient();
      final response = await dioClient.dio.post('/verifications', data: {'text': text});
      final data = response.data;
      final verificationId = data['verification_id'];
      if (mounted) {
        // Navigate or update
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Verification submitted: $verificationId')),
        );
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final verdictColors = context.verdictColors;

    return Scaffold(
      appBar: AppBar(title: const Text("New Verification")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              "Enter AI Response or Text to Verify:",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: TextField(
                controller: _textController,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                decoration: const InputDecoration(
                  hintText: "Paste AI-generated response or claims here...",
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: verdictColors.contradicted)),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _isLoading ? null : _submitVerification,
              child: _isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text("Run Verification Engine"),
            ),
          ],
        ),
      ),
    );
  }
}
