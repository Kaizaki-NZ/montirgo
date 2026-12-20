import 'package:flutter/material.dart';

import '../core/app_icons.dart';

/// Kolom kata sandi dengan tombol lihat/sembunyikan.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.validator,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.autofillHints = const [AutofillHints.password],
  });

  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String> autofillHints;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _tersembunyi = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _tersembunyi,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: widget.autofillHints,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onSubmitted,
      validator: widget.validator,
      decoration: InputDecoration(
        hintText: 'Kata sandi',
        suffixIcon: IconButton(
          tooltip: _tersembunyi ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
          icon: Icon(_tersembunyi ? AppIcons.eye : AppIcons.eyeSlash),
          onPressed: () => setState(() => _tersembunyi = !_tersembunyi),
        ),
      ),
    );
  }
}
