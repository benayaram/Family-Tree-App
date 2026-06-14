import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  
  // Create / Join controllers
  final _familyIdController = TextEditingController();
  final _familyPasscodeController = TextEditingController();
  final _inviteCodeController = TextEditingController();

  bool _isLogin = true;
  bool _obscurePassword = true;
  
  // Registration Type: true = Create, false = Join
  bool _isCreateTree = true;

  // Verification state for joining
  bool _familyVerified = false;
  bool _verifyingFamily = false;
  List<dynamic> _unlinkedProfiles = [];
  String? _selectedProfileId;
  String? _verificationError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _familyIdController.dispose();
    _familyPasscodeController.dispose();
    _inviteCodeController.dispose();
    super.dispose();
  }

  void _verifyFamily() async {
    final familyId = _familyIdController.text.trim();
    final passcode = _familyPasscodeController.text.trim();

    if (familyId.isEmpty || passcode.length != 6) {
      setState(() {
        _verificationError = 'Enter a valid Family Code and 6-digit passcode.';
      });
      return;
    }

    setState(() {
      _verifyingFamily = true;
      _verificationError = null;
      _familyVerified = false;
    });

    try {
      final result = await ApiService.verifyFamilyAndPasscode(familyId, passcode);
      setState(() {
        _familyVerified = true;
        _unlinkedProfiles = result['profiles'] ?? [];
        if (_unlinkedProfiles.isNotEmpty) {
          _selectedProfileId = _unlinkedProfiles.first['_id'];
        } else {
          _selectedProfileId = null;
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Family credentials verified! Choose your profile node below.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _verificationError = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      setState(() {
        _verifyingFamily = false;
      });
    }
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (_isLogin) {
      await authProvider.login(
        _emailController.text.trim(),
        _passwordController.text,
      );
    } else {
      if (_isCreateTree) {
        await authProvider.register(
          _nameController.text.trim(),
          _emailController.text.trim(),
          _passwordController.text,
          passcode: _familyPasscodeController.text.trim(),
        );
      } else {
        if (!_familyVerified) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please verify the Family credentials first.'),
              backgroundColor: Colors.amber,
            ),
          );
          return;
        }
        await authProvider.register(
          _nameController.text.trim(),
          _emailController.text.trim(),
          _passwordController.text,
          familyId: _familyIdController.text.trim().toUpperCase(),
          profileId: _selectedProfileId,
          inviteCode: _inviteCodeController.text.trim(),
          passcode: _familyPasscodeController.text.trim(),
        );
      }
    }

    if (authProvider.errorMessage != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authProvider.errorMessage!),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Widget _buildLogo() {
    return Center(
      child: Container(
        width: 100,
        height: 100,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFF10B981), Color(0xFFF59E0B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF10B981).withValues(alpha: 0.3),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Container(
          margin: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            color: Color(0xFF0A0E1A),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [Color(0xFF10B981), Color(0xFFF59E0B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ).createShader(bounds),
              child: const Icon(
                Icons.nature_people_outlined,
                size: 48,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A), // Deep Cosmic Dark
      body: Stack(
        children: [
          // Background Glow Effect
          Positioned(
            top: -100,
            left: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF10B981).withValues(alpha: 0.12),
                    blurRadius: 100,
                    spreadRadius: 50,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            right: -50,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                    blurRadius: 100,
                    spreadRadius: 50,
                  ),
                ],
              ),
            ),
          ),

          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 450),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildLogo(),
                    const SizedBox(height: 20),
                    Text(
                      'Family Tree & Memory Hub',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        foreground: Paint()
                          ..shader = const LinearGradient(
                            colors: [Color(0xFF10B981), Color(0xFFF59E0B)],
                          ).createShader(
                            const Rect.fromLTWH(0.0, 0.0, 350.0, 70.0),
                          ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isLogin
                          ? 'Preserve your lineage and memories securely.'
                          : 'Begin building a private space for your family.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Auth Card
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: const Color(0xFF151F32).withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF2A364F).withValues(alpha: 0.6),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!_isLogin) ...[
                              // Toggle segment: Create vs Join
                              Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0A0E1A),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFF2A364F)),
                                ),
                                padding: const EdgeInsets.all(4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () {
                                          setState(() {
                                            _isCreateTree = true;
                                            _familyVerified = false;
                                            _verificationError = null;
                                          });
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(vertical: 10),
                                          decoration: BoxDecoration(
                                            color: _isCreateTree
                                                ? const Color(0xFF151F32)
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'Create Tree',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: _isCreateTree ? Colors.white : const Color(0xFF94A3B8),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () {
                                          setState(() {
                                            _isCreateTree = false;
                                            _familyVerified = false;
                                            _verificationError = null;
                                          });
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(vertical: 10),
                                          decoration: BoxDecoration(
                                            color: !_isCreateTree
                                                ? const Color(0xFF151F32)
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'Join Tree',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: !_isCreateTree ? Colors.white : const Color(0xFF94A3B8),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                            ],

                            // JOIN FLOW: STEP 1 (Verify Family Code + Passcode)
                            if (!_isLogin && !_isCreateTree && !_familyVerified) ...[
                              Text(
                                'Family Tree Credentials',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _familyIdController,
                                style: const TextStyle(color: Colors.white),
                                decoration: _inputDecoration(
                                  'Family Code (e.g. FAM-XXXXXX)',
                                  Icons.group_outlined,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _familyPasscodeController,
                                style: const TextStyle(color: Colors.white),
                                keyboardType: TextInputType.number,
                                maxLength: 6,
                                decoration: _inputDecoration(
                                  '6-Digit Family Passcode',
                                  Icons.lock_outline,
                                ).copyWith(counterText: ''),
                              ),
                              if (_verificationError != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _verificationError!,
                                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                                ),
                              ],
                              const SizedBox(height: 16),
                              _verifyingFamily
                                  ? const Center(
                                      child: CircularProgressIndicator(color: Color(0xFF10B981)),
                                    )
                                  : ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF151F32),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          side: const BorderSide(color: Color(0xFF2A364F)),
                                        ),
                                      ),
                                      onPressed: _verifyFamily,
                                      icon: const Icon(Icons.verified_outlined, size: 20),
                                      label: const Text('Verify & Fetch Profiles'),
                                    ),
                            ] 
                            
                            // LOGIN FORM OR (CREATE TREE FLOW / VERIFIED JOIN FLOW)
                            else ...[
                              if (!_isLogin) ...[
                                TextFormField(
                                  controller: _nameController,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _inputDecoration('Full Name', Icons.person_outline),
                                  validator: (value) =>
                                      value == null || value.isEmpty ? 'Please enter your name' : null,
                                ),
                                const SizedBox(height: 16),
                              ],
                              TextFormField(
                                controller: _emailController,
                                style: const TextStyle(color: Colors.white),
                                keyboardType: TextInputType.emailAddress,
                                decoration: _inputDecoration('Email Address', Icons.email_outlined),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter your email';
                                  }
                                  if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
                                    return 'Please enter a valid email';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _passwordController,
                                style: const TextStyle(color: Colors.white),
                                obscureText: _obscurePassword,
                                decoration: _inputDecoration('Password', Icons.lock_outline).copyWith(
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                      color: const Color(0xFF94A3B8),
                                    ),
                                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                  ),
                                ),
                                validator: (value) =>
                                    value == null || value.length < 6 ? 'Password must be at least 6 characters' : null,
                              ),

                              // CREATE FLOW EXTRA FIELD: Passcode
                              if (!_isLogin && _isCreateTree) ...[
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: _familyPasscodeController,
                                  style: const TextStyle(color: Colors.white),
                                  keyboardType: TextInputType.number,
                                  maxLength: 6,
                                  decoration: _inputDecoration(
                                    'Define 6-Digit Join Passcode',
                                    Icons.security_outlined,
                                  ).copyWith(
                                    helperText: 'Others will need this 6-digit code to join your tree.',
                                    helperStyle: const TextStyle(color: Color(0xFF64748B)),
                                    counterText: '',
                                  ),
                                  validator: (value) =>
                                      value == null || value.trim().length != 6
                                          ? 'Passcode must be exactly 6 digits'
                                          : null,
                                ),
                              ],

                              // JOIN FLOW EXTRA FIELDS (ONLY WHEN VERIFIED)
                              if (!_isLogin && !_isCreateTree && _familyVerified) ...[
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.06),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.2)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.check_circle_outline, color: Color(0xFF10B981), size: 20),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Verified Family: ${_familyIdController.text.trim().toUpperCase()}',
                                          style: const TextStyle(color: Color(0xFF10B981), fontSize: 13, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          setState(() {
                                            _familyVerified = false;
                                          });
                                        },
                                        style: TextButton.styleFrom(
                                          padding: EdgeInsets.zero,
                                          minimumSize: const Size(40, 20),
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: const Text('Change', style: TextStyle(color: Colors.amber, fontSize: 12)),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (_unlinkedProfiles.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8.0),
                                    child: Text(
                                      'No unclaimed profiles found in this tree. Contact admin to add a profile node.',
                                      style: TextStyle(color: Colors.amberAccent, fontSize: 13),
                                    ),
                                  )
                                else ...[
                                  DropdownButtonFormField<String>(
                                    initialValue: _selectedProfileId,
                                    dropdownColor: const Color(0xFF151F32),
                                    style: const TextStyle(color: Colors.white),
                                    decoration: _inputDecoration('Select Your Profile Node', Icons.person_outline),
                                    items: _unlinkedProfiles.map((dynamic p) {
                                      return DropdownMenuItem<String>(
                                        value: p['_id'],
                                        child: Text(p['name'] ?? ''),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      setState(() => _selectedProfileId = val);
                                    },
                                    validator: (value) => value == null ? 'Please select your profile' : null,
                                  ),
                                  const SizedBox(height: 16),
                                  TextFormField(
                                    controller: _inviteCodeController,
                                    style: const TextStyle(color: Colors.white),
                                    decoration: _inputDecoration('Profile Security invite Code', Icons.security_outlined),
                                    validator: (value) => value == null || value.trim().isEmpty
                                        ? 'Please enter the invite security code'
                                        : null,
                                  ),
                                ],
                              ],

                              const SizedBox(height: 24),
                              authProvider.isLoading
                                  ? const Center(
                                      child: CircularProgressIndicator(color: Color(0xFF10B981)),
                                    )
                                  : Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        gradient: const LinearGradient(
                                          colors: [Color(0xFF10B981), Color(0xFFF59E0B)],
                                        ),
                                      ),
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          shadowColor: Colors.transparent,
                                          padding: const EdgeInsets.symmetric(vertical: 16),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                        ),
                                        onPressed: _submit,
                                        child: Text(
                                          _isLogin ? 'Sign In' : 'Create Account',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _isLogin ? "Don't have an account? " : "Already have an account? ",
                          style: const TextStyle(color: Color(0xFF94A3B8)),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _isLogin = !_isLogin;
                              _familyVerified = false;
                              _verificationError = null;
                              authProvider.clearErrors();
                            });
                          },
                          child: Text(
                            _isLogin ? 'Register' : 'Login',
                            style: const TextStyle(
                              color: Color(0xFF10B981),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
      prefixIcon: Icon(icon, color: const Color(0xFF94A3B8), size: 20),
      filled: true,
      fillColor: const Color(0xFF0A0E1A),
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2A364F)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFEF4444)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
      ),
    );
  }
}
