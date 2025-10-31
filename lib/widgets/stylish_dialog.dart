import 'package:flutter/material.dart';

void showStylishDialog({
  required BuildContext context,
  required String title,
  required String content,
  required VoidCallback onConfirm,
}) {
  showDialog(
    context: context,
    builder: (BuildContext context) {
      return Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.0),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: _buildDialogContent(context, title, content, onConfirm),
      );
    },
  );
}

Widget _buildDialogContent(
  BuildContext context,
  String title,
  String content,
  VoidCallback onConfirm,
) {
  return Stack(
    children: <Widget>[
      Container(
        padding: const EdgeInsets.only(
          top: 66.0,
          bottom: 16.0,
          left: 16.0,
          right: 16.0,
        ),
        margin: const EdgeInsets.only(top: 45.0),
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.rectangle,
          borderRadius: BorderRadius.circular(20.0),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 10.0,
              offset: Offset(0.0, 10.0),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              style: const TextStyle(
                fontSize: 24.0,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16.0),
            Text(
              content,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16.0,
              ),
            ),
            const SizedBox(height: 24.0),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text('CANCEL'),
                ),
                const SizedBox(width: 8.0),
                ElevatedButton(
                  onPressed: onConfirm,
                  child: const Text('OPEN'),
                ),
              ],
            ),
          ],
        ),
      ),
      const Positioned(
        left: 16.0,
        right: 16.0,
        child: CircleAvatar(
          backgroundColor: Colors.blueAccent,
          radius: 45.0,
          child: Icon(
            Icons.info_outline,
            color: Colors.white,
            size: 50.0,
          ),
        ),
      ),
    ],
  );
}
