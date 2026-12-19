import 'package:flutter/material.dart';

const blue = Color(0xFF2563EB);
const pale = Color(0xFFE9F0FF);
const background = Color(0xFFF5F8FF);
const ink = Color(0xFF0F172A);
const muted = Color(0xFF52637C);
const subtle = Color(0xFF8295B1);
const line = Color(0xFFDFE7F2);
const danger = Color(0xFFDC2626);
const heading = TextStyle(
  color: ink,
  fontSize: 22,
  fontWeight: FontWeight.w700,
);
const label = TextStyle(
  color: muted,
  fontSize: 12,
  fontWeight: FontWeight.w500,
);
const bold = TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w600);

ThemeData appTheme() {
  final radius = BorderRadius.circular(12);
  final shape = RoundedRectangleBorder(borderRadius: radius);
  final button = FilledButton.styleFrom(
    minimumSize: const Size(0, 48),
    shape: shape,
    textStyle: const TextStyle(
      fontFamily: 'Inter',
      fontWeight: FontWeight.w600,
      fontSize: 15,
    ),
  );
  return ThemeData(
    fontFamily: 'Inter',
    scaffoldBackgroundColor: background,
    colorScheme: ColorScheme.fromSeed(seedColor: blue).copyWith(
      primary: blue,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: ink,
      error: danger,
    ),
    filledButtonTheme: FilledButtonThemeData(style: button),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button.copyWith(
        side: const WidgetStatePropertyAll(BorderSide(color: blue, width: 1.3)),
        backgroundColor: const WidgetStatePropertyAll(Colors.white),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    dividerTheme: const DividerThemeData(color: line, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(color: subtle, fontSize: 14),
      prefixIconColor: subtle,
      suffixIconColor: subtle,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: line),
      ),
      border: OutlineInputBorder(borderRadius: radius),
    ),
  );
}

void feedbackBar(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              error ? Icons.error : Icons.check_circle,
              size: 20,
              color: error ? Colors.redAccent : Colors.greenAccent,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.padding = const EdgeInsets.all(14),
  });
  final Widget child;
  final Color color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0F163878),
          blurRadius: 9,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: child,
  );
}

class Initials extends StatelessWidget {
  const Initials(this.name, {super.key, this.owner = false});
  final String name;
  final bool owner;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    backgroundColor: owner ? blue : pale,
    foregroundColor: owner ? Colors.white : blue,
    radius: owner ? 28 : 20,
    child: Text(
      name
          .trim()
          .split(RegExp(r'\s+'))
          .where((s) => s.isNotEmpty)
          .take(2)
          .map((s) => s.characters.first.toUpperCase())
          .join(),
      style: TextStyle(fontWeight: FontWeight.w600, fontSize: owner ? 18 : 14),
    ),
  );
}

String? emailError(String? value) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
    ? null
    : 'Masukkan email yang valid.';
String? phoneError(String? value) =>
    RegExp(r'^\+?\d{8,15}$')
        .hasMatch((value ?? '').replaceAll(RegExp(r'[-\s]'), ''))
    ? null
    : 'Periksa nomor telepon.';

class Field extends StatelessWidget {
  const Field(
    this.title,
    this.controller, {
    super.key,
    this.hint,
    this.icon,
    this.suffix,
    this.type,
    this.hide = false,
    this.validator,
    this.onSubmit,
    this.onChanged,
    this.limit,
    this.autofill,
    this.enabled = true,
  });
  final String title;
  final TextEditingController controller;
  final String? hint;
  final IconData? icon;
  final Widget? suffix;
  final TextInputType? type;
  final bool hide;
  final FormFieldValidator<String>? validator;
  final VoidCallback? onSubmit;
  final ValueChanged<String>? onChanged;
  final int? limit;
  final String? autofill;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: label),
      const SizedBox(height: 6),
      TextFormField(
        controller: controller,
        enabled: enabled,
        keyboardType: type,
        obscureText: hide,
        maxLength: limit,
        autofillHints: autofill == null ? null : [autofill!],
        autocorrect: false,
        style: const TextStyle(fontSize: 14),
        textInputAction: onSubmit == null
            ? TextInputAction.next
            : TextInputAction.done,
        onFieldSubmitted: onSubmit == null ? null : (_) => onSubmit!(),
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: hint,
          counterText: '',
          prefixIcon: icon == null ? null : Icon(icon, size: 19),
          suffixIcon: suffix,
        ),
        validator:
            validator ??
            (v) => (v?.trim().isEmpty ?? true) ? '$title wajib diisi.' : null,
      ),
    ],
  );
}

class Notice extends StatelessWidget {
  const Notice(this.icon, this.title, this.message, {super.key, this.action});
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: pale,
            child: Icon(icon, color: blue, size: 28),
          ),
          const SizedBox(height: 14),
          Text(title, style: bold, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message, style: label, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    ),
  );
}
