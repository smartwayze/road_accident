import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import '../services/notification_service.dart';
import '../utils/theme.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _notificationsEnabled = true;
  bool _emergencyAlertsEnabled = true;
  bool _locationSharingEnabled = true;

  String _userName = '';
  String _userEmail = '';
  String _userPhone = '';
  bool _isLoading = true;
  File? _profileImageFile;

  late final DatabaseReference _userRef;
  final ImagePicker _picker = ImagePicker();

  static const _darkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0D47A1), Color(0xFF6A1B9A), Color(0xFF1A237E)],
  );

  static const _lightGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE3F2FD), Color(0xFFF3E5F5), Color(0xFFEDE7F6)],
  );

  @override
  void initState() {
    super.initState();
    _initUserRef();
    _listenToUserData();
    _loadProfileImage();
  }

  void _initUserRef() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      _userRef = FirebaseDatabase.instance.ref('users/$uid');
    }
  }

  void _listenToUserData() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() => _isLoading = false);
      return;
    }

    FirebaseDatabase.instance.ref('users/$uid').onValue.listen((event) {
      final data = event.snapshot.value;
      if (data == null || !mounted) return;

      final map = Map<String, dynamic>.from(data as Map);
      setState(() {
        _userName = map['name'] as String? ?? '';
        _userEmail = map['email'] as String? ?? '';
        _userPhone = map['phone'] as String? ?? '';
        _isLoading = false;
      });
    }, onError: (_) {
      if (mounted) setState(() => _isLoading = false);
    });
  }

  Future<void> _loadProfileImage() async {
    final prefs = await SharedPreferences.getInstance();
    final imagePath = prefs.getString('profileImagePath');
    if (imagePath != null && File(imagePath).existsSync()) {
      setState(() {
        _profileImageFile = File(imagePath);
      });
    }
  }

  // ✅ NEW: Pick image from camera or gallery
  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 512,
      );

      if (picked == null) return; // User cancelled

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('profileImagePath', picked.path);

      if (mounted) {
        setState(() {
          _profileImageFile = File(picked.path);
        });
        _showSnackBar('Profile photo updated!', isSuccess: true);
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to pick image. Check permissions.');
      }
    }
  }

  Future<void> _removeProfileImage() async {
    if (_profileImageFile != null && await _profileImageFile!.exists()) {
      await _profileImageFile!.delete();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('profileImagePath');
    setState(() {
      _profileImageFile = null;
    });
    _showSnackBar('Photo removed', isSuccess: true);
  }

  Future<void> _saveToFirebase({
    required String name,
    required String email,
  }) async {
    await _userRef.update({
      'name': name,
      'email': email,
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('userName', name);
    await prefs.setString('userEmail', email);
  }

  void _showEditProfileDialog() {
    final nameController = TextEditingController(text: _userName);
    final emailController = TextEditingController(text: _userEmail);
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final dialogBg = isDark ? const Color(0xFF1E1E2E) : Colors.white;
          final textColor = isDark ? Colors.white : Colors.black87;
          final labelColor = isDark ? Colors.white70 : Colors.black54;
          final borderColor = isDark ? Colors.white24 : Colors.grey.shade400;
          final accentPurple = const Color(0xFF8B5CF6);

          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            backgroundColor: dialogBg,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
                  decoration: BoxDecoration(
                    gradient: isDark ? _darkGradient : _lightGradient,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.edit, color: Colors.white, size: 20),
                      const SizedBox(width: 10),
                      const Text('Edit Profile',
                          style: TextStyle(color: Colors.white, fontSize: 18,
                              fontWeight: FontWeight.bold)),
                      const Spacer(),
                      GestureDetector(
                        onTap: saving ? null : () => Navigator.pop(context),
                        child: const Icon(Icons.close, color: Colors.white70, size: 20),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: formKey,
                    child: Column(children: [
                      TextFormField(
                        controller: nameController,
                        textCapitalization: TextCapitalization.words,
                        style: TextStyle(color: textColor),
                        decoration: InputDecoration(
                          labelText: 'Full Name',
                          labelStyle: TextStyle(color: labelColor),
                          prefixIcon: Icon(Icons.person_outline, color: accentPurple),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: borderColor)),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 2),
                          ),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Name cannot be empty'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        style: TextStyle(color: textColor),
                        decoration: InputDecoration(
                          labelText: 'Email',
                          labelStyle: TextStyle(color: labelColor),
                          prefixIcon: Icon(Icons.email_outlined, color: accentPurple),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: borderColor)),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 2),
                          ),
                        ),
                        validator: (v) =>
                        (v == null || !v.contains('@'))
                            ? 'Enter a valid email'
                            : null,
                      ),
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: saving ? null : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          side: BorderSide(color: borderColor),
                          foregroundColor: textColor,
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: saving
                            ? null
                            : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDialogState(() => saving = true);
                          try {
                            await _saveToFirebase(
                              name: nameController.text.trim(),
                              email: emailController.text.trim(),
                            );
                            if (mounted) Navigator.pop(context);
                            _showSnackBar('Profile updated!', isSuccess: true);
                          } catch (e) {
                            setDialogState(() => saving = false);
                            _showSnackBar('Failed to save. Try again.');
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accentPurple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: saving
                            ? const SizedBox(
                            width: 18, height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                            : const Text('Save',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ]),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showThemePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1E1E2E)
          : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: ThemeNotifier.instance,
        builder: (context, themeMode, _) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final textColor = isDark ? Colors.white : Colors.black87;
          final subColor = isDark ? Colors.grey.shade400 : Colors.grey.shade700;
          final tileBg = isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100;
          final borderColor = isDark ? Colors.white24 : Colors.grey.shade300;
          final accentPurple = const Color(0xFF8B5CF6);
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 40, height: 4,
                  decoration: BoxDecoration(color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 20),
              Text('App Theme',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textColor)),
              const SizedBox(height: 6),
              Text('Choose your preferred appearance',
                  style: TextStyle(color: subColor, fontSize: 13)),
              const SizedBox(height: 24),
              _themeOptionTile(
                label: 'Light Mode', subtitle: 'Bright & clean interface',
                icon: Icons.light_mode_rounded, iconColor: Colors.orange.shade600,
                iconBg: Colors.orange.shade50,
                selected: themeMode == ThemeMode.light,
                isDark: isDark, tileBg: tileBg, borderColor: borderColor,
                accentPurple: accentPurple,
                onTap: () async {
                  await ThemeNotifier.instance.setDark(false);
                  if (mounted) Navigator.pop(context);
                },
              ),
              const SizedBox(height: 12),
              _themeOptionTile(
                label: 'Dark Mode', subtitle: 'Easy on the eyes at night',
                icon: Icons.dark_mode_rounded, iconColor: accentPurple,
                iconBg: accentPurple.withOpacity(0.2),
                selected: themeMode == ThemeMode.dark,
                isDark: isDark, tileBg: tileBg, borderColor: borderColor,
                accentPurple: accentPurple,
                onTap: () async {
                  await ThemeNotifier.instance.setDark(true);
                  if (mounted) Navigator.pop(context);
                },
              ),
              const SizedBox(height: 12),
              _themeOptionTile(
                label: 'System Default', subtitle: 'Follows your device setting',
                icon: Icons.settings_suggest_rounded,
                iconColor: Colors.blue.shade700, iconBg: Colors.blue.shade50,
                selected: themeMode == ThemeMode.system,
                isDark: isDark, tileBg: tileBg, borderColor: borderColor,
                accentPurple: accentPurple,
                onTap: () async {
                  await ThemeNotifier.instance.setMode(ThemeMode.system);
                  if (mounted) Navigator.pop(context);
                },
              ),
            ]),
          );
        },
      ),
    );
  }

  Widget _themeOptionTile({
    required String label, required String subtitle,
    required IconData icon, required Color iconColor, required Color iconBg,
    required bool selected, required VoidCallback onTap,
    required bool isDark, required Color tileBg, required Color borderColor,
    required Color accentPurple,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? accentPurple.withOpacity(0.15) : tileBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accentPurple : borderColor,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(children: [
          Container(padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                  color: iconBg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: iconColor, size: 22)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: selected ? accentPurple : (isDark ? Colors.white : Colors.black87))),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: TextStyle(fontSize: 12, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600)),
              ])),
          if (selected)
            Icon(Icons.check_circle_rounded, color: accentPurple, size: 22),
        ]),
      ),
    );
  }

  // ✅ FIXED: Camera and Gallery now call _pickImage
  void _showProfilePicOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1E1E2E)
          : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final textColor = isDark ? Colors.white : Colors.black87;
        final accentPurple = const Color(0xFF8B5CF6);
        final accentBlue = const Color(0xFF3B82F6);
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 4,
                decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 20),
            Text('Profile Photo',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold,
                    color: textColor)),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _photoOption(
                icon: Icons.camera_alt,
                label: 'Camera',
                color: accentBlue,
                isDark: isDark,
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera); // ✅ FIXED
                },
              ),
              _photoOption(
                icon: Icons.photo_library,
                label: 'Gallery',
                color: accentPurple,
                isDark: isDark,
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery); // ✅ FIXED
                },
              ),
              _photoOption(
                icon: Icons.delete_outline,
                label: 'Remove',
                color: Colors.red.shade700,
                isDark: isDark,
                onTap: () {
                  Navigator.pop(context);
                  _removeProfileImage();
                },
              ),
            ]),
            const SizedBox(height: 12),
          ]),
        );
      },
    );
  }

  Widget _photoOption({required IconData icon, required String label,
    required Color color, required bool isDark, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        Container(width: 64, height: 64,
            decoration: BoxDecoration(color: color.withOpacity(0.2),
                shape: BoxShape.circle,
                border: Border.all(color: color.withOpacity(0.5), width: 1.5)),
            child: Icon(icon, color: color, size: 28)),
        const SizedBox(height: 8),
        Text(label, style: TextStyle(
            fontSize: 13,
            color: isDark ? Colors.white70 : Colors.black54,
            fontWeight: FontWeight.w500)),
      ]),
    );
  }

  void _showFeedbackDialog() {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool submitting = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final bgColor = isDark ? const Color(0xFF1E1E2E) : Colors.white;
          final textColor = isDark ? Colors.white : Colors.black87;
          final labelColor = isDark ? Colors.white70 : Colors.black54;
          final borderColor = isDark ? Colors.white24 : Colors.grey.shade400;
          final accentPurple = const Color(0xFF8B5CF6);
          return AlertDialog(
            backgroundColor: bgColor,
            title: Text('Send Feedback', style: TextStyle(color: textColor)),
            content: Form(
              key: formKey,
              child: TextFormField(
                controller: controller,
                maxLines: 5,
                style: TextStyle(color: textColor),
                decoration: InputDecoration(
                  hintText: 'Write your feedback here...',
                  hintStyle: TextStyle(color: labelColor),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderColor)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderColor)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 2)),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter some feedback'
                    : null,
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.pop(context),
                child: Text('Cancel', style: TextStyle(color: labelColor)),
              ),
              ElevatedButton(
                onPressed: submitting
                    ? null
                    : () async {
                  if (!formKey.currentState!.validate()) return;
                  setDialogState(() => submitting = true);
                  await Future.delayed(const Duration(milliseconds: 500));
                  if (mounted) {
                    Navigator.pop(context);
                    _showSnackBar('Thank you for your feedback!', isSuccess: true);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentPurple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: submitting
                    ? const SizedBox(
                  width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
                    : const Text('Submit'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _logout() async {
    showDialog(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final bgColor = isDark ? const Color(0xFF1E1E2E) : Colors.white;
        final textColor = isDark ? Colors.white : Colors.black87;
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          backgroundColor: bgColor,
          title: Text('Logout', style: TextStyle(color: textColor)),
          content: Text('Are you sure you want to logout?',
              style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context),
                child: Text('Cancel', style: TextStyle(color: isDark ? Colors.white70 : Colors.black54))),
            TextButton(
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('isLoggedIn', false);
                if (mounted) {
                  Navigator.pushReplacement(context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()));
                }
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _launchURL(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  void _showSnackBar(String message, {bool isSuccess = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        Icon(isSuccess ? Icons.check_circle : Icons.info_outline,
            color: Colors.white, size: 18),
        const SizedBox(width: 8),
        Text(message),
      ]),
      backgroundColor: isSuccess ? Colors.green.shade700 : const Color(0xFF8B5CF6),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      margin: const EdgeInsets.all(12),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeNotifier.instance,
      builder: (context, themeMode, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final gradient = isDark ? _darkGradient : _lightGradient;
        final cardColor = isDark ? const Color(0xCC1E1E2E) : Colors.white.withOpacity(0.9);
        final textColor = isDark ? Colors.white : Colors.black87;
        final textTertiary = isDark ? Colors.white54 : Colors.black45;
        final borderColor = isDark ? Colors.white12 : Colors.grey.shade200;
        final accentPurple = const Color(0xFF8B5CF6);
        final accentBlue = const Color(0xFF3B82F6);

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Container(
            decoration: BoxDecoration(gradient: gradient),
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : CustomScrollView(slivers: [
              SliverAppBar(
                expandedHeight: 280,
                pinned: true,
                backgroundColor: Colors.transparent,
                foregroundColor: isDark ? Colors.white : Colors.black87,
                title: Text('Profile',
                    style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.bold)),
                flexibleSpace: FlexibleSpaceBar(
                  background: SafeArea(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 16),
                        Stack(children: [
                          Container(
                            width: 100, height: 100,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDark ? Colors.white12 : Colors.black12,
                              border: Border.all(color: isDark ? Colors.white54 : Colors.black26, width: 3),
                              boxShadow: [BoxShadow(
                                  color: Colors.black.withOpacity(0.3),
                                  blurRadius: 20, spreadRadius: 4)],
                            ),
                            child: ClipOval(
                              child: _profileImageFile != null
                                  ? Image.file(_profileImageFile!, fit: BoxFit.cover)
                                  : Center(
                                child: _userName.isNotEmpty
                                    ? Text(
                                  _userName[0].toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 40,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white : Colors.black87,
                                  ),
                                )
                                    : Icon(Icons.person,
                                    size: 52, color: isDark ? Colors.white : Colors.black87),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0, right: 0,
                            child: GestureDetector(
                              onTap: _showProfilePicOptions,
                              child: Container(
                                width: 32, height: 32,
                                decoration: BoxDecoration(
                                  color: Colors.white, shape: BoxShape.circle,
                                  boxShadow: [BoxShadow(
                                      color: Colors.black.withOpacity(0.2),
                                      blurRadius: 6)],
                                ),
                                child: Icon(Icons.camera_alt,
                                    size: 17, color: accentPurple),
                              ),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 12),
                        Text(
                          _userName.isNotEmpty ? _userName : 'Loading...',
                          style: TextStyle(
                              color: isDark ? Colors.white : Colors.black87,
                              fontSize: 22, fontWeight: FontWeight.bold,
                              letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 4),
                        Text(_userEmail,
                            style: TextStyle(
                                color: isDark ? Colors.white70 : Colors.black54,
                                fontSize: 13)),
                        if (_userPhone.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(_userPhone,
                              style: TextStyle(
                                  color: isDark ? Colors.white54 : Colors.black45,
                                  fontSize: 12)),
                        ],
                        const SizedBox(height: 14),
                        GestureDetector(
                          onTap: _showEditProfileDialog,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withOpacity(0.15)
                                  : Colors.black.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: isDark ? Colors.white38 : Colors.black26,
                                  width: 1),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.edit,
                                      color: isDark ? Colors.white : Colors.black87,
                                      size: 15),
                                  const SizedBox(width: 6),
                                  Text('Edit Profile',
                                      style: TextStyle(
                                          color: isDark ? Colors.white : Colors.black87,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13)),
                                ]),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(child: Column(children: [
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                      boxShadow: [BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
                          blurRadius: 12, offset: const Offset(0, 4))],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _statItem('Trips', '147', Icons.directions_car,
                            color: accentBlue, isDark: isDark),
                        _divider(isDark),
                        _statItem('Safe', '132', Icons.check_circle,
                            color: Colors.green.shade500, isDark: isDark),
                        _divider(isDark),
                        _statItem('Alerts', '23', Icons.notifications_active,
                            color: Colors.orange.shade600, isDark: isDark),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _sectionLabel('Settings', isDark),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                      boxShadow: [BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
                          blurRadius: 12, offset: const Offset(0, 4))],
                    ),
                    child: Column(children: [
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: accentPurple.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(themeMode == ThemeMode.dark
                              ? Icons.dark_mode_rounded
                              : themeMode == ThemeMode.light
                              ? Icons.light_mode_rounded
                              : Icons.settings_suggest_rounded,
                              color: accentPurple, size: 20),
                        ),
                        title: Text('App Theme',
                            style: TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 14, color: textColor)),
                        subtitle: Text(
                          themeMode == ThemeMode.dark ? 'Dark Mode'
                              : themeMode == ThemeMode.light ? 'Light Mode' : 'System Default',
                          style: TextStyle(color: textTertiary, fontSize: 12),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: accentPurple,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text('Change',
                              style: TextStyle(color: Colors.white,
                                  fontSize: 11, fontWeight: FontWeight.w700)),
                        ),
                        onTap: _showThemePicker,
                      ),
                      _line(isDark),
                      _switchTile(
                        title: 'Push Notifications',
                        subtitle: 'Receive real-time alerts',
                        icon: Icons.notifications,
                        iconBg: accentBlue.withOpacity(0.2),
                        iconColor: accentBlue,
                        value: _notificationsEnabled,
                        isDark: isDark,
                        onChanged: (v) {
                          setState(() => _notificationsEnabled = v);
                          if (v) NotificationService.initialize();
                        },
                      ),
                      _switchTile(
                        title: 'Emergency Alerts',
                        subtitle: 'Auto-notify emergency services',
                        icon: Icons.emergency,
                        iconBg: Colors.red.withOpacity(0.2),
                        iconColor: Colors.red.shade400,
                        value: _emergencyAlertsEnabled,
                        isDark: isDark,
                        onChanged: (v) =>
                            setState(() => _emergencyAlertsEnabled = v),
                      ),
                      _switchTile(
                        title: 'Location Sharing',
                        subtitle: 'Share location for better predictions',
                        icon: Icons.location_on,
                        iconBg: Colors.green.withOpacity(0.2),
                        iconColor: Colors.green.shade500,
                        value: _locationSharingEnabled,
                        isDark: isDark,
                        isLast: true,
                        onChanged: (v) =>
                            setState(() => _locationSharingEnabled = v),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 20),
                _sectionLabel('Support', isDark),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                      boxShadow: [BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
                          blurRadius: 12, offset: const Offset(0, 4))],
                    ),
                    child: Column(children: [
                      _navTile(icon: Icons.help, iconBg: accentPurple.withOpacity(0.2),
                          iconColor: accentPurple,
                          title: 'Help Center', subtitle: 'FAQs and guides',
                          isDark: isDark,
                          onTap: () => _launchURL('https://example.com/help')),
                      _navTile(icon: Icons.feedback,
                          iconBg: Colors.orange.withOpacity(0.2),
                          iconColor: Colors.orange.shade400,
                          title: 'Send Feedback', subtitle: 'Help us improve',
                          isDark: isDark,
                          onTap: _showFeedbackDialog),
                      _navTile(icon: Icons.info, iconBg: accentBlue.withOpacity(0.2),
                          iconColor: accentBlue,
                          title: 'About', subtitle: 'Version 1.0.0',
                          isDark: isDark, isLast: true,
                          onTap: _showAboutDialog),
                    ]),
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _logout,
                      icon: const Icon(Icons.logout),
                      label: const Text('Logout',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade400,
                        side: BorderSide(color: Colors.red.shade400, width: 1.5),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
              ])),
            ]),
          ),
        );
      },
    );
  }

  Widget _sectionLabel(String label, bool isDark) => Padding(
    padding: const EdgeInsets.only(left: 24, bottom: 10),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(label,
          style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
              color: isDark ? Colors.white : Colors.black87)),
    ),
  );

  Widget _divider(bool isDark) => Container(height: 40, width: 1,
      color: isDark ? Colors.white24 : Colors.grey.shade300);

  Widget _line(bool isDark) =>
      Divider(height: 1, color: isDark ? Colors.white12 : Colors.grey.shade200);

  Widget _switchTile({
    required String title, required String subtitle,
    required IconData icon, required Color iconBg, required Color iconColor,
    required bool value, required bool isDark,
    required ValueChanged<bool> onChanged, bool isLast = false,
  }) {
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor = isDark ? Colors.white54 : Colors.black54;
    return Column(children: [
      SwitchListTile(
        title: Text(title, style: TextStyle(
            fontWeight: FontWeight.w600, fontSize: 14, color: textColor)),
        subtitle: Text(subtitle,
            style: TextStyle(color: subColor, fontSize: 12)),
        secondary: Container(padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: iconColor, size: 20)),
        activeColor: const Color(0xFF8B5CF6),
        activeTrackColor: const Color(0xFF8B5CF6).withOpacity(0.3),
        value: value,
        onChanged: onChanged,
      ),
      if (!isLast) _line(isDark),
    ]);
  }

  Widget _navTile({
    required IconData icon, required Color iconBg, required Color iconColor,
    required String title, required String subtitle,
    required bool isDark, required VoidCallback onTap, bool isLast = false,
  }) {
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor = isDark ? Colors.white54 : Colors.black54;
    final trailingColor = isDark ? Colors.white38 : Colors.grey.shade500;
    return Column(children: [
      ListTile(
        leading: Container(padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: iconColor, size: 20)),
        title: Text(title, style: TextStyle(
            fontWeight: FontWeight.w600, fontSize: 14, color: textColor)),
        subtitle: Text(subtitle,
            style: TextStyle(color: subColor, fontSize: 12)),
        trailing: Icon(Icons.arrow_forward_ios,
            size: 14, color: trailingColor),
        onTap: onTap,
      ),
      if (!isLast) _line(isDark),
    ]);
  }

  Widget _statItem(String label, String value, IconData icon,
      {required Color color, required bool isDark}) {
    final textColor = isDark ? Colors.white54 : Colors.black54;
    return Column(children: [
      Container(padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 22)),
      const SizedBox(height: 8),
      Text(value, style: TextStyle(fontSize: 20,
          fontWeight: FontWeight.bold, color: color)),
      const SizedBox(height: 3),
      Text(label, style: TextStyle(fontSize: 11, color: textColor)),
    ]);
  }

  void _showAboutDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentPurple = const Color(0xFF8B5CF6);
    showDialog(
      context: context,
      builder: (context) => AboutDialog(
        applicationName: 'Traffic Safety AI',
        applicationVersion: '1.0.0',
        applicationIcon: Icon(Icons.directions_car, size: 48, color: accentPurple),
        children: [
          const SizedBox(height: 16),
          Text('AI-powered traffic safety system providing real-time '
              'risk predictions and safe route recommendations.'),
          const SizedBox(height: 8),
          Text('© 2026 Traffic Safety AI. All rights reserved.',
              style: TextStyle(color: isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontSize: 12)),
        ],
      ),
    );
  }
}