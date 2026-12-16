import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/error_text.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/gold_button.dart';
import 'auth_providers.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _salonName = TextEditingController();
  bool _isOwner = true;
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password, _confirm, _salonName]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final repo = ref.read(authRepositoryProvider);
    try {
      if (_isOwner) {
        await repo.registerOwner(
          name: _name.text,
          email: _email.text,
          phone: _phone.text,
          password: _password.text,
          salonName: _salonName.text,
        );
      } else {
        await repo.registerCustomer(
          name: _name.text,
          email: _email.text,
          phone: _phone.text,
          password: _password.text,
        );
      }
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Salon Owner'), icon: Icon(Icons.store)),
                    ButtonSegment(value: false, label: Text('Customer'), icon: Icon(Icons.person)),
                  ],
                  selected: {_isOwner},
                  onSelectionChanged: (s) => setState(() => _isOwner = s.first),
                ),
                const SizedBox(height: 20),
                if (_isOwner)
                  AppTextField(
                    controller: _salonName,
                    label: 'Salon name',
                    icon: Icons.storefront,
                    validator: (v) => Validators.required(v, 'Salon name'),
                  ),
                AppTextField(
                  controller: _name,
                  label: 'Your full name',
                  icon: Icons.person_outline,
                  validator: (v) => Validators.required(v, 'Name'),
                ),
                AppTextField(
                  controller: _phone,
                  label: 'Mobile number',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: Validators.phone,
                ),
                AppTextField(
                  controller: _email,
                  label: 'Email',
                  icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  validator: Validators.email,
                ),
                AppTextField(
                  controller: _password,
                  label: 'Password',
                  icon: Icons.lock_outline,
                  obscure: true,
                  validator: Validators.password,
                ),
                AppTextField(
                  controller: _confirm,
                  label: 'Confirm password',
                  icon: Icons.lock_outline,
                  obscure: true,
                  validator: (v) =>
                      v == _password.text ? null : 'Passwords do not match',
                ),
                if (_isOwner)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text('Your 14-day free trial starts automatically.',
                        style: TextStyle(color: Colors.grey)),
                  ),
                GoldButton(
                  label: _isOwner ? 'Register my salon' : 'Create account',
                  onPressed: _submit,
                  loading: _loading,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
