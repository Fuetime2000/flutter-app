import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

import '../models/profile.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../constants/app_colors.dart';

class ProfileManagementScreen extends StatefulWidget {
  final Profile? initialProfile;

  const ProfileManagementScreen({
    super.key,
    this.initialProfile,
  });

  @override
  State<ProfileManagementScreen> createState() => _ProfileManagementScreenState();
}

class _ProfileManagementScreenState extends State<ProfileManagementScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  
  // Controllers for form fields
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _bioController = TextEditingController();
  final _professionController = TextEditingController();
  final _locationController = TextEditingController();
  final _educationController = TextEditingController();
  final _experienceController = TextEditingController();
  final _skillsController = TextEditingController();
  final _hourlyRateController = TextEditingController();
  
  // State variables
  bool _isLoading = false;
  bool _isSaving = false;
  bool _isUploadingImage = false;
  bool _isGettingLocation = false;
  bool _hasChanges = false;
  File? _selectedImage;
  String? _currentPhotoUrl;
  DateTime? _selectedDateOfBirth;
  String _selectedRateType = 'hourly';
  bool _hasImageError = false;
  
  final List<String> _rateTypes = ['hourly', 'daily', 'monthly'];
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _initializeProfile();
    _addChangeListeners();
  }

  void _addChangeListeners() {
    _fullNameController.addListener(() => _markAsChanged());
    _emailController.addListener(() => _markAsChanged());
    _phoneController.addListener(() => _markAsChanged());
    _bioController.addListener(() => _markAsChanged());
    _professionController.addListener(() => _markAsChanged());
    _locationController.addListener(() => _markAsChanged());
    _educationController.addListener(() => _markAsChanged());
    _experienceController.addListener(() => _markAsChanged());
    _skillsController.addListener(() => _markAsChanged());
    _hourlyRateController.addListener(() => _markAsChanged());
  }

  void _markAsChanged() {
    if (!_hasChanges) {
      setState(() {
        _hasChanges = true;
      });
    }
  }

  Future<void> _getCurrentLocation() async {
    if (_isGettingLocation) return;

    setState(() {
      _isGettingLocation = true;
    });

    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enable location services')),
        );
        return;
      }

      // Check location permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permissions are denied')),
          );
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location permissions are permanently denied, please enable them in app settings'),
            duration: Duration(seconds: 5),
          ),
        );
        return;
      }

      // Get current position
      final position = await Geolocator.getCurrentPosition();
      
      // Get address from coordinates
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final address = [
          if (place.street != null && place.street!.isNotEmpty) place.street,
          if (place.subLocality != null && place.subLocality!.isNotEmpty) place.subLocality,
          if (place.locality != null && place.locality!.isNotEmpty) place.locality,
          if (place.postalCode != null && place.postalCode!.isNotEmpty) place.postalCode,
          if (place.country != null && place.country!.isNotEmpty) place.country,
        ].where((part) => part != null && part.isNotEmpty).join(', ');

        if (mounted) {
          setState(() {
            _locationController.text = address;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _locationController.text = '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error getting location: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGettingLocation = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    _professionController.dispose();
    _locationController.dispose();
    _educationController.dispose();
    _experienceController.dispose();
    _skillsController.dispose();
    _hourlyRateController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _initializeProfile() {
    if (widget.initialProfile != null) {
      final profile = widget.initialProfile!;
      _fullNameController.text = profile.fullName;
      _emailController.text = profile.email;
      _phoneController.text = profile.phoneNumber ?? '';
      _bioController.text = profile.bio ?? '';
      _professionController.text = profile.profession ?? '';
      _locationController.text = profile.location ?? '';
      _educationController.text = profile.education ?? '';
      _experienceController.text = profile.experience ?? '';
      _skillsController.text = profile.skills ?? '';
      _hourlyRateController.text = profile.hourlyRate?.toString() ?? '';
      _currentPhotoUrl = profile.photoUrl;
      _selectedDateOfBirth = profile.dateOfBirth;
      _selectedRateType = profile.rateType;
    } else {
      _loadUserProfile();
    }
  }

  Future<void> _loadUserProfile() async {
    setState(() => _isLoading = true);
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id');
      
      if (userId == null) {
        throw Exception('User ID not found');
      }
      
      final apiService = ApiService();
      final response = await apiService.getUserProfile(userId);
      
      if (response.isNotEmpty) {
        final profile = Profile.fromJson(response);
        _fullNameController.text = profile.fullName;
        _emailController.text = profile.email;
        _phoneController.text = profile.phoneNumber ?? '';
        _bioController.text = profile.bio ?? '';
        _professionController.text = profile.profession ?? '';
        _locationController.text = profile.location ?? '';
        _educationController.text = profile.education ?? '';
        _experienceController.text = profile.experience ?? '';
        _skillsController.text = profile.skills ?? '';
        _hourlyRateController.text = profile.hourlyRate?.toString() ?? '';
        _currentPhotoUrl = profile.photoUrl;
        _selectedDateOfBirth = profile.dateOfBirth;
        _selectedRateType = profile.rateType;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading profile: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickImage() async {
    try {
      setState(() {
        _hasImageError = false;
      });

      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      ).onError((error, stackTrace) {
        if (error is PlatformException) {
          if (error.code == 'photo_access_denied') {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Please grant gallery access to upload images'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
        }
        return null;
      });
      
      if (image != null) {
        // Check file size (e.g., 5MB limit)
        final file = File(image.path);
        final fileSize = await file.length();
        const maxSize = 5 * 1024 * 1024; // 5MB
        
        if (fileSize > maxSize) {
          if (mounted) {
            setState(() {
              _hasImageError = true;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Image size should be less than 5MB'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
        
        setState(() {
          _selectedImage = file;
          _hasImageError = false;
          _hasChanges = true;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking image: ${e.toString()}')),
      );
    }
  }

  Future<void> _selectDateOfBirth() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDateOfBirth ?? DateTime.now().subtract(const Duration(days: 365 * 25)),
      firstDate: DateTime(1950),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 16)), // Minimum 16 years old
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: Theme.of(context).primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );
    
    if (picked != null && picked != _selectedDateOfBirth) {
      setState(() {
        _selectedDateOfBirth = picked;
        _hasChanges = true;
      });
    }
  }

  bool _validateForm() {
    // Basic validation
    if (_fullNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your full name'),
          backgroundColor: Colors.orange,
        ),
      );
      return false;
    }

    if (_emailController.text.trim().isEmpty || 
        !_emailController.text.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid email address'),
          backgroundColor: Colors.orange,
        ),
      );
      return false;
    }

    if (_hourlyRateController.text.isNotEmpty) {
      final rate = double.tryParse(_hourlyRateController.text);
      if (rate == null || rate <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter a valid hourly rate'),
            backgroundColor: Colors.orange,
          ),
        );
        return false;
      }
    }

    return true;
  }

  Future<bool> _uploadProfileImage() async {
    if (_selectedImage == null) return true; // No image to upload

    setState(() => _isUploadingImage = true);
    final apiService = ApiService();

    try {
      await apiService.uploadProfileImage(_selectedImage!);
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to upload image: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return false;
    } finally {
      if (mounted) {
        setState(() => _isUploadingImage = false);
      }
    }
  }

  Future<void> _saveProfile() async {
    if (!mounted) return;
    
    // Save any pending changes from form fields
    _formKey.currentState?.save();
    
    // Validate form
    if (_formKey.currentState == null || !_formKey.currentState!.validate()) {
      return;
    }
    
    // Additional custom validation
    if (!_validateForm()) {
      return;
    }

    // Don't proceed if there's an image error
    if (_hasImageError) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please fix the image error before saving'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    if (!mounted) return;
    setState(() => _isSaving = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id');
      
      if (userId == null) {
        throw Exception('User ID not found');
      }

      // Prepare profile data
      final profileData = <String, dynamic>{
        'full_name': _fullNameController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim(),
        'bio': _bioController.text.trim(),
        'profession': _professionController.text.trim(),
        'location': _locationController.text.trim(),
        'education': _educationController.text.trim(),
        'experience': _experienceController.text.trim(),
        'skills': _skillsController.text.trim(),
        'payment_rate': _hourlyRateController.text.isNotEmpty 
            ? double.tryParse(_hourlyRateController.text) 
            : null,
        'payment_type': _selectedRateType.isNotEmpty ? _selectedRateType : 'hourly',
        if (_selectedDateOfBirth != null)
          'date_of_birth': '${_selectedDateOfBirth!.year}-${_selectedDateOfBirth!.month.toString().padLeft(2, '0')}-${_selectedDateOfBirth!.day.toString().padLeft(2, '0')}',
      }..removeWhere((key, value) => value == null);

      // Update profile using AuthProvider to ensure state is updated everywhere
      final authProvider = context.read<AuthProvider>();
      
      // Update the profile data
      final success = await authProvider.updateProfile(profileData);
      
      if (success) {
        // Force refresh the user data to ensure UI is up to date
        if (mounted) {
          // Update local state first for immediate UI update
          if (profileData.containsKey('payment_rate') || profileData.containsKey('hourly_rate')) {
            final rate = profileData['payment_rate'] ?? profileData['hourly_rate'];
            _hourlyRateController.text = rate?.toString() ?? '';
          }
          if (profileData.containsKey('payment_type') || profileData.containsKey('rate_type')) {
            _selectedRateType = (profileData['payment_type'] ?? profileData['rate_type'] ?? 'hourly').toString();
          }
          if (profileData.containsKey('location')) {
            _locationController.text = profileData['location'].toString();
          }
          
          // Refresh from server to ensure we have the latest data
          await authProvider.getUserInfo();
          
          // Show success message
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Profile updated successfully!'),
                backgroundColor: Colors.green,
                duration: Duration(seconds: 2),
              ),
            );
            
            // Notify any listeners that the profile was updated
            if (widget.initialProfile != null) {
              // Create a new map with the updated values
              final updatedValues = {
                'hourly_rate': _hourlyRateController.text.isNotEmpty 
                    ? double.tryParse(_hourlyRateController.text) 
                    : null,
                'payment_rate': _hourlyRateController.text.isNotEmpty 
                    ? double.tryParse(_hourlyRateController.text) 
                    : null,
                'rate_type': _selectedRateType,
                'payment_type': _selectedRateType,
                'location': _locationController.text,
              }..removeWhere((key, value) => value == null);
              
              // Call the update method with the new values
              widget.initialProfile!.updateFromMap(updatedValues);
              
              // Force a rebuild of the widget tree
              setState(() {
                // This will trigger a rebuild with the updated values
              });
              
              // Also update the auth provider's user info
              final userInfo = Map<String, dynamic>.from(authProvider.userInfo ?? {});
              userInfo.addAll({
                'hourly_rate': updatedValues['hourly_rate'],
                'payment_rate': updatedValues['payment_rate'],
                'rate_type': updatedValues['rate_type'],
                'payment_type': updatedValues['payment_type'],
                'location': updatedValues['location'],
              });
              
              // Update auth provider with the new values
              authProvider.setUserInfo(userInfo);
            }
          }
        }
      }
      
      // Upload image if selected
      if (_selectedImage != null && mounted) {
        try {
          final uploadSuccess = await _uploadProfileImage();
          if (!uploadSuccess && mounted) {
            // Show error but don't prevent profile update if image upload fails
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Profile updated, but there was an error updating the profile image.'),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 3),
              ),
            );
          } else if (mounted) {
            // Refresh the profile to get the updated image URL
            await _loadUserProfile();
          }
        } catch (e) {
          debugPrint('Error uploading profile image: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Profile updated, but there was an error updating the profile image.'),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 3),
              ),
            );
          }
        }
      }
      
      // Force refresh of user info to get the latest data if still mounted
      if (mounted) {
        await authProvider.getUserInfo();
        
        // Update any local state that might depend on the profile
        if (mounted) {
          setState(() {
            // Any local state updates can go here
          });
        }
      }
      if (mounted) {
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
        
        // Return true to indicate changes were successfully saved
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating profile: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildProfileHeader() {
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    Theme.of(context).primaryColor.withOpacity(0.6),
                    Theme.of(context).colorScheme.secondary.withOpacity(0.6),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).cardColor,
                  width: 4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipOval(
                child: _selectedImage != null
                    ? Image.file(
                        _selectedImage!,
                        width: 120,
                        height: 120,
                        fit: BoxFit.cover,
                      )
                    : _currentPhotoUrl != null && _currentPhotoUrl!.isNotEmpty
                        ? Image.network(
                            ApiService.getProfileImageUrl(_currentPhotoUrl!),
                            width: 120,
                            height: 120,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: Theme.of(context).cardColor,
                                child: Icon(
                                  Icons.person,
                                  size: 60,
                                  color: Theme.of(context).hintColor,
                                ),
                              );
                            },
                          )
                        : Container(
                            color: Theme.of(context).cardColor,
                            child: Icon(
                              Icons.person,
                              size: 60,
                              color: Theme.of(context).hintColor,
                            ),
                          ),
              ),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: _isUploadingImage
                    ? const Padding(
                        padding: EdgeInsets.all(8.0),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                      )
                    : IconButton(
                        icon: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                        onPressed: _isUploadingImage ? null : _pickImage,
                        padding: const EdgeInsets.all(8),
                        constraints: const BoxConstraints(),
                      ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          _fullNameController.text,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          _emailController.text,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).hintColor,
              ),
        ),
      ],
    );
  }

  Widget _buildSection({required String title, required List<Widget> children}) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).primaryColor,
                  ),
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    bool readOnly = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        validator: validator,
        readOnly: readOnly,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon, color: Theme.of(context).primaryColor),
          filled: true,
          fillColor: readOnly ? Colors.grey[200] : Theme.of(context).cardColor,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.0),
            borderSide: BorderSide(
              color: Theme.of(context).dividerColor,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.0),
            borderSide: BorderSide(
              color: Theme.of(context).dividerColor.withOpacity(0.5),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.0),
            borderSide: BorderSide(
              color: Theme.of(context).primaryColor,
              width: 2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDateField() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: _selectDateOfBirth,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: 'Date of Birth',
            prefixIcon: Icon(Icons.calendar_today, color: Theme.of(context).primaryColor),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Theme.of(context).dividerColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5)),
            ),
            filled: true,
            fillColor: Theme.of(context).cardColor,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          ),
          child: Text(
            _selectedDateOfBirth != null
                ? '${_selectedDateOfBirth!.day}/${_selectedDateOfBirth!.month}/${_selectedDateOfBirth!.year}'
                : 'Select date of birth',
            style: TextStyle(
              color: _selectedDateOfBirth != null
                  ? Theme.of(context).textTheme.bodyLarge?.color
                  : Theme.of(context).hintColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentTypeField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 8, bottom: 4),
          child: Text(
            'Payment Type',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        InputDecorator(
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedRateType,
              isExpanded: true,
              icon: const Icon(Icons.arrow_drop_down, color: Colors.grey),
              items: _rateTypes.map((type) {
                return DropdownMenuItem<String>(
                  value: type,
                  child: Text(
                    type[0].toUpperCase() + type.substring(1),
                    style: const TextStyle(fontSize: 14, color: Colors.black87),
                  ),
                );
              }).toList(),
              onChanged: (String? value) {
                if (value != null && mounted) {
                  setState(() {
                    _selectedRateType = value;
                    _hasChanges = true;
                  });
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  Future<bool> _onWillPop() async {
    // If no changes were made, just pop without returning true
    if (!_hasChanges) {
      return true;
    }

    // Show a stylish confirmation dialog for unsaved changes
    final shouldPop = await showDialog<bool>(
      context: context,
      barrierDismissible: false, // Prevent dismissing by tapping outside
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.0),
        ),
        elevation: 8.0,
        child: Container(
          padding: const EdgeInsets.all(24.0),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(20.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with icon
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12.0),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.orange.shade700,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16.0),
                  Expanded(
                    child: Text(
                      'Unsaved Changes',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).textTheme.bodyLarge?.color,
                          ),
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 24.0),
              
              // Message
              Text(
                'You have unsaved changes that will be lost if you leave this page. What would you like to do?',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Colors.grey.shade700,
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              
              const SizedBox(height: 32.0),
              
              // Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // Cancel Button
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.0),
                        side: BorderSide(
                          color: Theme.of(context).primaryColor,
                          width: 1.5,
                        ),
                      ),
                    ),
                    child: Text(
                      'CANCEL',
                      style: TextStyle(
                        color: Theme.of(context).primaryColor,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  
                  const SizedBox(width: 12.0),
                  
                  // Discard Button
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade50,
                      foregroundColor: Colors.red.shade700,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                    ),
                    child: const Text(
                      'DISCARD',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    return shouldPop ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
      appBar: AppBar(
        title: const Text('Manage Profile'),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).textTheme.titleLarge?.color,
        actions: [
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            TextButton.icon(
              onPressed: _saveProfile,
              icon: const Icon(Icons.save),
              label: const Text('Save'),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).primaryColor,
              ),
            ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Theme.of(context).scaffoldBackgroundColor,
                            AppColors.primaryLight.withOpacity(0.1),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _formKey,
                child: ListView(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildProfileHeader(),
                    const SizedBox(height: 24),
                    _buildSection(
                      title: 'Personal Information',
                      children: [
                        _buildTextField(
                          controller: _fullNameController,
                          label: 'Full Name',
                          icon: Icons.person_outline,
                          hint: 'Enter your full name',
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Full name is required';
                            }
                            return null;
                          },
                        ),
                        _buildTextField(
                          controller: _emailController,
                          label: 'Email',
                          icon: Icons.email_outlined,
                          hint: 'Email address cannot be changed',
                          readOnly: true,
                        ),
                        _buildTextField(
                          controller: _phoneController,
                          label: 'Phone Number',
                          icon: Icons.phone_outlined,
                          hint: 'Phone number cannot be changed',
                          readOnly: true,
                        ),
                        _buildDateField(),
                      ],
                    ),
                    _buildSection(
                      title: 'Professional Information',
                      children: [
                        _buildTextField(
                          controller: _professionController,
                          label: 'Profession',
                          icon: Icons.work_outline,
                          hint: 'e.g., Software Developer, Electrician',
                        ),
                        // Location field with current location button
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(left: 8, bottom: 4),
                                child: Text(
                                  'Location',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _locationController,
                                      decoration: InputDecoration(
                                        hintText: 'Enter your location',
                                        prefixIcon: const Icon(Icons.location_on_outlined, color: Colors.grey),
                                        filled: true,
                                        fillColor: Theme.of(context).cardColor,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12.0),
                                          borderSide: BorderSide(
                                            color: Theme.of(context).dividerColor,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12.0),
                                          borderSide: BorderSide(
                                            color: Theme.of(context).dividerColor.withOpacity(0.5),
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12.0),
                                          borderSide: BorderSide(
                                            color: Theme.of(context).primaryColor,
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                      onChanged: (value) {
                                        if (!_hasChanges) {
                                          setState(() {
                                            _hasChanges = true;
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).primaryColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Theme.of(context).primaryColor.withOpacity(0.3),
                                        width: 1,
                                      ),
                                    ),
                                    child: IconButton(
                                      icon: _isGettingLocation
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
                                              ),
                                            )
                                          : const Icon(Icons.my_location, color: Colors.blue),
                                      onPressed: _getCurrentLocation,
                                      tooltip: 'Use current location',
                                      padding: const EdgeInsets.all(12),
                                      constraints: const BoxConstraints(),
                                    ),
                                  ),
                                ],
                              ),
                              if (_locationController.text.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4, left: 8),
                                  child: Text(
                                    'Location will help others find you more easily',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _buildTextField(
                          controller: _bioController,
                          label: 'Bio',
                          icon: Icons.description_outlined,
                          hint: 'Tell us about yourself',
                          maxLines: 3,
                        ),
                        _buildTextField(
                          controller: _experienceController,
                          label: 'Experience (Years)',
                          icon: Icons.timeline,
                          hint: 'Years of experience',
                          keyboardType: TextInputType.number,
                        ),
                        _buildTextField(
                          controller: _skillsController,
                          label: 'Skills',
                          icon: Icons.star_outline,
                          hint: 'Comma-separated skills',
                          maxLines: 2,
                        ),
                      ],
                    ),
                    _buildSection(
                      title: 'Payment Details',
                      children: [
                        // Payment Charge and Type Row
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Payment Charge Input
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(left: 8, bottom: 4),
                                    child: Text(
                                      'Payment Charge',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.grey.shade300),
                                    ),
                                    child: TextFormField(
                                      controller: _hourlyRateController,
                                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                                      decoration: InputDecoration(
                                        prefixIcon: const Icon(Icons.currency_rupee, size: 20, color: Colors.grey),
                                        hintText: '0.00',
                                        border: InputBorder.none,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                        isDense: true,
                                      ),
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            // Payment Type Dropdown
                            Expanded(
                              flex: 2,
                              child: _buildPaymentTypeField(),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _saveProfile,
                        icon: _isSaving
                            ? Container()
                            : const Icon(Icons.save_alt, color: Colors.white),
                        label: _isSaving
                            ? const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Text('Saving...'),
                                ],
                              )
                            : const Text(
                                'Save Profile',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 4,
                          shadowColor: Theme.of(context).primaryColor.withOpacity(0.4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
      ),
    ),
    );
  }
}
