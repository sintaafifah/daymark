
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;

import '../services/user_service.dart';
import '../services/auth_service.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
final _nameController = TextEditingController();
final _emailController = TextEditingController();

final _currentPasswordController = TextEditingController();
final _newPasswordController = TextEditingController();
final _confirmPasswordController = TextEditingController();

bool _isPasswordVisible = false;
bool _isNewPasswordVisible = false;
bool _isConfirmPasswordVisible = false;
bool _hasPasswordProvider = false;
bool _changePassword = false;

  String? _photoBase64;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isPickingImage = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
void dispose() {
  _nameController.dispose();
  _emailController.dispose();
  _currentPasswordController.dispose();
  _newPasswordController.dispose();
  _confirmPasswordController.dispose();
  super.dispose();
}

  Future<void> _loadProfile() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) return;
      _hasPasswordProvider =
    AuthService.hasEmailPasswordProvider(user);

      final profile = await UserService.getUserProfile(user.uid);

      if (!mounted) return;

      _nameController.text =
          profile?['name'] ?? user.displayName ?? '';

      _emailController.text =
          profile?['email'] ?? user.email ?? '';

      _photoBase64 = profile?['photoBase64'] as String?;

    } catch (e) {
      if (mounted) {
        _showMessage('Gagal memuat profil: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickImage() async {
    try {
      setState(() => _isPickingImage = true);

      final selectedFile = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png'],
      );

      if (selectedFile == null || selectedFile.path == null) {
        return;
      }

      final bytes = await File(selectedFile.path!).readAsBytes();

      final decodedImage = img.decodeImage(bytes);

      if (decodedImage == null) {
        throw Exception('Format gambar tidak dapat dibaca.');
      }

      // Potong menjadi persegi dan perkecil resolusi.
      final resizedImage = img.copyResizeCropSquare(
        decodedImage,
        size: 256,
      );

      // Kompres menjadi JPEG.
      final compressedBytes = img.encodeJpg(
        resizedImage,
        quality: 60,
      );

      if (compressedBytes.length > 700 * 1024) {
        throw Exception('Ukuran foto terlalu besar. Pilih foto lain.');
      }

      if (!mounted) return;

      setState(() {
        _photoBase64 = base64Encode(compressedBytes);
      });

    } catch (e) {
      if (mounted) {
        _showMessage('Gagal memilih foto: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isPickingImage = false);
      }
    }
  }

  void _removePhoto() {
    setState(() {
      _photoBase64 = null;
    });
  }

  
Future<void> _saveProfile() async {
  if (!_formKey.currentState!.validate()) return;

  final user = FirebaseAuth.instance.currentUser;

  if (user == null) {
    _showMessage('Silakan login kembali.');
    return;
  }

  final newName = _nameController.text.trim();
  final newEmail = _emailController.text.trim();

  final emailChanged =
      newEmail.toLowerCase() != (user.email ?? '').toLowerCase();

  setState(() => _isSaving = true);

  try {
    // 1. Tambahkan atau ubah kata sandi jika diminta.
    if (_changePassword) {
      await AuthService.setOrChangePassword(
        newPassword: _newPasswordController.text,
        currentPassword: _hasPasswordProvider
            ? _currentPasswordController.text
            : null,
      );

      // Setelah akun Google ditautkan dengan password,
      // akun sekarang juga memiliki provider email/password.
      _hasPasswordProvider = true;
    }

    // 2. Ajukan perubahan email sebelum menyimpan profil lainnya.
    if (emailChanged) {
      await user.verifyBeforeUpdateEmail(newEmail);
    }

    // 3. Perbarui nama di Firebase Authentication.
    if (newName != user.displayName) {
      await user.updateDisplayName(newName);
    }

    // 4. Simpan nama dan foto profil di Firestore.
    await UserService.updateUserProfile(
      uid: user.uid,
      data: {
        'name': newName,
        'photoBase64': _photoBase64,
        'photoUrl': null,
      },
    );

    if (!mounted) return;

    if (emailChanged && _changePassword) {
      _showMessage(
        'Profil dan kata sandi berhasil diperbarui. '
        'Periksa email baru untuk verifikasi.',
      );
    } else if (emailChanged) {
      _showMessage(
        'Profil tersimpan. Periksa email baru untuk verifikasi perubahan email.',
      );
    } else if (_changePassword) {
      _showMessage('Profil dan kata sandi berhasil diperbarui.');
    } else {
      _showMessage('Informasi profil berhasil diperbarui.');
    }

    Navigator.pop(context, true);
  } on FirebaseAuthException catch (e) {
    if (!mounted) return;

    String message;

    switch (e.code) {
      case 'requires-recent-login':
        message = 'Silakan login ulang sebelum melakukan perubahan akun.';
        break;
      case 'email-already-in-use':
        message = 'Email tersebut sudah digunakan akun lain.';
        break;
      case 'invalid-email':
        message = 'Format email tidak valid.';
        break;
      case 'wrong-password':
      case 'invalid-credential':
        message = 'Kata sandi saat ini tidak benar.';
        break;
      case 'weak-password':
        message = 'Kata sandi terlalu lemah.';
        break;
      case 'provider-already-linked':
        message = 'Akun sudah terhubung dengan metode email/password.';
        break;
      case 'too-many-requests':
        message = 'Terlalu banyak percobaan. Coba lagi nanti.';
        break;
      default:
        message = e.message ?? 'Gagal memperbarui akun.';
    }

    _showMessage(message);
  } catch (e) {
    if (mounted) {
      _showMessage('Gagal menyimpan profil: $e');
    }
  } finally {
    if (mounted) {
      setState(() => _isSaving = false);
    }
  }
}

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _buildPhoto() {
    final colors = Theme.of(context).colorScheme;

    ImageProvider? imageProvider;

    if (_photoBase64 != null && _photoBase64!.isNotEmpty) {
      try {
        imageProvider = MemoryImage(base64Decode(_photoBase64!));
      } catch (_) {
        imageProvider = null;
      }
    }

    final name = _nameController.text.trim();
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'P';

    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        CircleAvatar(
          radius: 53,
          backgroundColor: colors.primary.withValues(alpha: 0.14),
          backgroundImage: imageProvider,
          child: imageProvider == null
              ? Text(
                  initial,
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                )
              : null,
        ),
        Material(
          color: colors.primary,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: _isPickingImage ? null : _pickImage,
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: _isPickingImage
                  ? SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.onPrimary,
                      ),
                    )
                  : Icon(
                      Icons.camera_alt_outlined,
                      color: colors.onPrimary,
                      size: 19,
                    ),
            ),
          ),
        ),
      ],
    );
  }


Widget _buildPasswordSection() {
  final colors = Theme.of(context).colorScheme;

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Keamanan akun',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        _hasPasswordProvider
            ? 'Perbarui kata sandi akunmu.'
            : 'Tambahkan kata sandi agar bisa login menggunakan email.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 12),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          _hasPasswordProvider
              ? 'Ubah kata sandi'
              : 'Tambahkan kata sandi',
        ),
        value: _changePassword,
        onChanged: (value) {
          setState(() {
            _changePassword = value;
          });
        },
      ),
      if (_changePassword) ...[
        if (_hasPasswordProvider) ...[
          _buildPasswordInput(
            controller: _currentPasswordController,
            label: 'Kata sandi saat ini',
            visible: _isPasswordVisible,
            onVisibilityChanged: (value) {
              setState(() => _isPasswordVisible = value);
            },
          ),
          const SizedBox(height: 16),
        ],
        _buildPasswordInput(
          controller: _newPasswordController,
          label: 'Kata sandi baru',
          visible: _isNewPasswordVisible,
          onVisibilityChanged: (value) {
            setState(() => _isNewPasswordVisible = value);
          },
        ),
        const SizedBox(height: 16),
        _buildPasswordInput(
          controller: _confirmPasswordController,
          label: 'Konfirmasi kata sandi baru',
          visible: _isConfirmPasswordVisible,
          onVisibilityChanged: (value) {
            setState(() => _isConfirmPasswordVisible = value);
          },
        ),
      ],
    ],
  );
}

Widget _buildPasswordInput({
  required TextEditingController controller,
  required String label,
  required bool visible,
  required ValueChanged<bool> onVisibilityChanged,
}) {
  final colors = Theme.of(context).colorScheme;

  return TextFormField(
    controller: controller,
    obscureText: !visible,
    validator: (value) {
      if (!_changePassword) return null;

      if (value == null || value.isEmpty) {
        return '$label wajib diisi.';
      }

      if (controller == _newPasswordController &&
          value.length < 6) {
        return 'Kata sandi minimal 6 karakter.';
      }

      if (controller == _confirmPasswordController &&
          value != _newPasswordController.text) {
        return 'Konfirmasi kata sandi tidak cocok.';
      }

      return null;
    },
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
        onPressed: () => onVisibilityChanged(!visible),
        icon: Icon(
          visible ? Icons.visibility_off : Icons.visibility,
        ),
      ),
      filled: true,
      fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.45),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
  );
}




  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 9),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, size: 20),
            filled: true,
            fillColor: colors.surfaceContainerHighest.withValues(
              alpha: 0.45,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: colors.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: colors.primary,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Edit informasi profil',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = constraints.maxWidth >= 700;

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 650),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: isDesktop ? 32 : 20,
                        vertical: 20,
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(
                                  alpha: 0.10,
                                ),
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Column(
                                children: [
                                  _buildPhoto(),
                                  const SizedBox(height: 14),
                                  TextButton(
                                    onPressed: _isPickingImage
                                        ? null
                                        : _pickImage,
                                    child: const Text('Ganti foto profil'),
                                  ),
                                  if (_photoBase64 != null)
                                    TextButton.icon(
                                      onPressed: _removePhoto,
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 17,
                                      ),
                                      label: const Text('Hapus foto'),
                                      style: TextButton.styleFrom(
                                        foregroundColor: colors.error,
                                      ),
                                    ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Gunakan foto terbaikmu untuk profil Daymark.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 28),
                            Text(
                              'Informasi pribadi',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Perbarui informasi akunmu di sini.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 22),
                            _buildTextField(
                              controller: _nameController,
                              label: 'Nama lengkap',
                              hint: 'Masukkan nama lengkap',
                              icon: Icons.person_outline,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Nama lengkap wajib diisi.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),
                            _buildTextField(
                              controller: _emailController,
                              label: 'Alamat email',
                              hint: 'nama@email.com',
                              icon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Email wajib diisi.';
                                }

                                if (!RegExp(
                                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                ).hasMatch(value.trim())) {
                                  return 'Format email tidak valid.';
                                }

                                return null;
                              },
                            ),
                            const SizedBox(height: 10),
                            Text(
  'Perubahan email memerlukan verifikasi melalui email baru.',
  style: theme.textTheme.bodySmall?.copyWith(
    color: colors.onSurfaceVariant,
  ),
),

// BAGIAN KEAMANAN AKUN
const SizedBox(height: 28),
_buildPasswordSection(),

const SizedBox(height: 32),

// TOMBOL SIMPAN
SizedBox(
  width: double.infinity,
  height: 52,
  child: FilledButton(
                                onPressed: _isSaving ? null : _saveProfile,
                                style: FilledButton.styleFrom(
                                  backgroundColor: colors.primary,
                                  foregroundColor: colors.onPrimary,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: _isSaving
                                    ? SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: colors.onPrimary,
                                        ),
                                      )
                                    : const Text(
                                        'Simpan perubahan',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
