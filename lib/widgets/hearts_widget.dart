// import 'package:flutter/material.dart';
// import '../services/progress_service.dart';
//
// class HeartsWidget extends StatefulWidget {
//   const HeartsWidget({super.key});
//
//   String get languageCode => null;
//
//   @override
//   State<HeartsWidget> createState() => _HeartsWidgetState();
// }
//
// class _HeartsWidgetState extends State<HeartsWidget> {
//   final ProgressService _progressService = ProgressService();
//   int _hearts = 5;
//
//   @override
//   void initState() {
//     super.initState();
//     _loadHearts();
//   }
//
//   Future<void> _loadHearts() async {
//     final hearts = await _progressService.getHearts(widget.languageCode);
//     setState(() => _hearts = hearts);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Row(
//       children: [
//         Icon(Icons.favorite, color: _hearts > 0 ? Colors.red : Colors.grey, size: 20),
//         const SizedBox(width: 4),
//         Text(
//           '$_hearts',
//           style: const TextStyle(color: Colors.white, fontSize: 14),
//         ),
//       ],
//     );
//   }
// }