import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:fuetime_app/providers/auth_provider.dart';
import 'package:fuetime_app/widgets/loading_overlay.dart';
import 'package:fuetime_app/utils/location_utils.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';

class _LocationSearchDelegate extends SearchDelegate<String> {
  final String initialQuery;
  
  _LocationSearchDelegate(this.initialQuery) : super(searchFieldLabel: 'Search location...');
  
  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }
  
  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        close(context, '');
      },
    );
  }
  
  @override
  Widget buildResults(BuildContext context) => _buildSearchResults();
  
  @override
  Widget buildSuggestions(BuildContext context) => _buildSearchResults();
  
  Widget _buildSearchResults() {
    if (query.isEmpty) {
      return const Center(
        child: Text('Enter a location to search'),
      );
    }
    
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _searchLocations(query),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        
        final locations = snapshot.data ?? [];
        
        if (locations.isEmpty) {
          return const Center(child: Text('No locations found'));
        }
        
        return ListView.builder(
          itemCount: locations.length,
          itemBuilder: (context, index) {
            final location = locations[index];
            final displayName = location['display_name'] ?? 'Unknown location';
            
            return ListTile(
              leading: const Icon(Icons.location_on),
              title: Text(displayName),
              onTap: () {
                close(context, displayName);
              },
            );
          },
        );
      },
    );
  }
  
  Future<List<Map<String, dynamic>>> _searchLocations(String query) async {
    try {
      final response = await http.get(
        Uri.parse('https://nominatim.openstreetmap.org/search?format=json&q=$query&addressdetails=1&limit=10'),
        headers: {'User-Agent': 'FueTimeApp/1.0'},
      );
      
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.cast<Map<String, dynamic>>();
      }
      return [];
    } catch (e) {
      throw Exception('Failed to search locations: $e');
    }
  }
}

class RegisterScreen extends StatefulWidget {
  final bool isClient;
  
  const RegisterScreen({
    Key? key,
    this.isClient = false,
  }) : super(key: key);

  @override
  _RegisterScreenState createState() => _RegisterScreenState();
}

// Common styling constants
const _primaryColor = Color(0xFFFFA000);
const _hintTextColor = Color(0xFF9E9E9E);
const _borderRadius = 12.0;
const _borderWidth = 1.5;
const _iconSize = 24.0;

// Common input decoration
InputDecoration _buildInputDecoration({
  required String labelText,
  required IconData prefixIcon,
  String? hintText,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    filled: true,
    fillColor: Colors.white.withOpacity(0.9),
    hintText: hintText,
    hintStyle: TextStyle(color: _hintTextColor),
    labelText: labelText,
    labelStyle: TextStyle(color: _primaryColor, fontSize: 14, fontWeight: FontWeight.w500),
    prefixIcon: Icon(prefixIcon, color: _primaryColor, size: _iconSize),
    suffixIcon: suffixIcon,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(_borderRadius),
      borderSide: BorderSide(color: _primaryColor, width: _borderWidth),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(_borderRadius),
      borderSide: BorderSide(color: _primaryColor, width: _borderWidth),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(_borderRadius),
      borderSide: BorderSide(color: _primaryColor, width: _borderWidth),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(_borderRadius),
      borderSide: BorderSide(color: Colors.red, width: _borderWidth),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(_borderRadius),
      borderSide: BorderSide(color: Colors.red, width: _borderWidth),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
  );
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _dobController = TextEditingController();
  final _professionController = TextEditingController();
  final List<String> _experienceRanges = [
    '0 year',
    '1-2 years',
    '3-5 years',
    '5-10 years',
    '10+ years'
  ];
  String? _selectedExperience;
  final _educationController = TextEditingController();
  final _locationController = TextEditingController();
  final _typeAheadController = TextEditingController();
  final _paymentChargeController = TextEditingController();
  final _skillsController = TextEditingController();
  
  String? _selectedPaymentType;
  File? _profileImage;
  final ImagePicker _picker = ImagePicker();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  late final AuthProvider _authProvider;

  @override
  void initState() {
    super.initState();
    _initializeForm();
    _authProvider = Provider.of<AuthProvider>(context, listen: false);
  }

  void _initializeForm() {
    // Initialize form fields here if needed
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _locationController.dispose();
    _typeAheadController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _dobController.dispose();
    _professionController.dispose();
    _educationController.dispose();
    _paymentChargeController.dispose();
    _skillsController.dispose();
    super.dispose();
  }

  bool _isLoadingLocation = false;

  Future<void> _getCurrentLocation() async {
    if (_isLoadingLocation) return;

    setState(() {
      _isLoadingLocation = true;
    });

    try {
      final position = await LocationUtils.getCurrentPosition();
      final address = await LocationUtils.getAddressFromLatLng(
        position.latitude,
        position.longitude,
      );
      
      if (mounted) {
        setState(() {
          final displayName = address?['display_name'] ?? 
              '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
          _locationController.text = displayName;
          _isLoadingLocation = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingLocation = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error getting location: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _showLocationSearch() async {
    final result = await showSearch<String>(
      context: context,
      delegate: _LocationSearchDelegate(_locationController.text),
    );

    if (result != null && result.isNotEmpty) {
      setState(() {
        _locationController.text = result;
      });
    }
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(const Duration(days: 365 * 18)),
      firstDate: DateTime(1900),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 13)),
    );
    if (picked != null) {
      setState(() {
        _dobController.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        setState(() {
          _profileImage = File(image.path);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to pick image'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_passwordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords do not match')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // First, if we have a profile image, upload it before registration
      String? imageUrl;
      if (_profileImage != null) {
        try {
          imageUrl = await _authProvider.uploadProfileImage(_profileImage!);
          debugPrint('Profile image uploaded successfully: $imageUrl');
        } catch (e) {
          debugPrint('Failed to upload profile image before registration: $e');
          // Continue with registration even if image upload fails
        }
      }

      // Register the user
      final success = await _authProvider.register(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        phone: _phoneController.text.trim(),
        userType: 'client', // Default to client type
        dateOfBirth: _dobController.text,
        profession: _professionController.text.isNotEmpty ? _professionController.text : null,
        experience: _selectedExperience ?? '',
        education: _educationController.text.isNotEmpty ? _educationController.text : null,
        location: _locationController.text,
        skills: _skillsController.text.isNotEmpty ? _skillsController.text : null,
        paymentType: _selectedPaymentType!,
        paymentCharge: _paymentChargeController.text.isNotEmpty ? _paymentChargeController.text : null,
        profileImage: _profileImage, // Pass the image file directly
      );

      // If registration was successful but we couldn't upload the image earlier, try again
      if (success && _profileImage != null && imageUrl == null) {
        try {
          await _authProvider.uploadProfileImage(_profileImage!);
          debugPrint('Profile image uploaded after registration');
        } catch (e) {
          debugPrint('Failed to upload profile image after registration: $e');
          // Continue even if image upload fails
        }
      }

      setState(() {
        _isLoading = false;
      });

      if (success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Registration successful! Welcome to FueTime.'),
              backgroundColor: Colors.green,
            ),
          );
          // Navigate to home screen with a slight delay for better UX
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) {
              Navigator.pushReplacementNamed(context, '/home');
            }
          });
        }
      } else if (mounted) {
        // Show error message from auth provider
        if (_authProvider.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_authProvider.errorMessage!)),
          );
        } else {
          // Fallback error message
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Registration failed. Please try again.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An error occurred: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9E6), // Light yellow background
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF8B6B00)), // Dark yellow/brown
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Create Account',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      body: Consumer<AuthProvider>(
        builder: (context, authProvider, _) {
          return LoadingOverlay(
            isLoading: authProvider.isLoading,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 16),
                    // Welcome Text
                    Text(
                      'Welcome!',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                        fontSize: 24,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Create your account to get started',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.grey[600],
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 32),
                    // Name Field
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Full Name',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00), // Dark yellow/brown
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _nameController,
                            style: const TextStyle(fontSize: 16),
                            decoration: _buildInputDecoration(
                              labelText: 'Full Name',
                              hintText: 'Enter your full name',
                              prefixIcon: Icons.person_outline,
                            ),
                            textCapitalization: TextCapitalization.words,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your name';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Email Field
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Email',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00), // Dark yellow/brown
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _emailController,
                            style: const TextStyle(fontSize: 16),
                            keyboardType: TextInputType.emailAddress,
                            decoration: _buildInputDecoration(
                              labelText: 'Email',
                              hintText: 'Enter your email',
                              prefixIcon: Icons.email_outlined,
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your email';
                              }
                              if (!RegExp(r'^[^@]+@[^\s]+\.[^\s]+$').hasMatch(value)) {
                                return 'Please enter a valid email';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Phone Field
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Phone Number',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00), // Dark yellow/brown
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _phoneController,
                            style: const TextStyle(fontSize: 16),
                            keyboardType: TextInputType.phone,
                            decoration: _buildInputDecoration(
                              labelText: 'Phone Number',
                              hintText: 'Enter your phone number',
                              prefixIcon: Icons.phone_outlined,
                            ).copyWith(
                              prefixText: '+',
                              prefixStyle: const TextStyle(
                                color: _primaryColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your phone number';
                              }
                              if (!RegExp(r'^\+?[0-9]{10,15}$').hasMatch(value)) {
                                return 'Please enter a valid phone number';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Date of Birth Field
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Date of Birth',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00), // Dark yellow/brown
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _dobController,
                            style: const TextStyle(fontSize: 16),
                            readOnly: true,
                            decoration: _buildInputDecoration(
                              labelText: 'Date of Birth',
                              hintText: 'Select your date of birth',
                              prefixIcon: Icons.calendar_today,
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.calendar_today, color: _primaryColor),
                                onPressed: _selectDate,
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please select your date of birth';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Profile Picture Upload
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Profile Picture',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00), // Dark yellow/brown
                            ),
                          ),
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: _pickImage,
                            child: Container(
                              height: 140,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.grey[200]!,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: _profileImage == null
                                  ? Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Color(0xFFFFF3E0), // Light amber background
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(Icons.add_a_photo, size: 28, color: Color(0xFFFFA000)), // Darker amber
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'Add Profile Photo',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                            color: Color(0xFF8B6B00), // Dark yellow/brown
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Recommended size: 500x500px',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[500],
                                          ),
                                        ),
                                      ],
                                    )
                                  : ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          Image.file(
                                            _profileImage!,
                                            fit: BoxFit.cover,
                                          ),
                                          Container(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  Colors.black.withOpacity(0.3),
                                                  Colors.transparent,
                                                  Colors.black.withOpacity(0.1),
                                                ],
                                              ),
                                            ),
                                            child: const Align(
                                              alignment: Alignment.topRight,
                                              child: Padding(
                                                padding: EdgeInsets.all(8.0),
                                                child: Icon(Icons.edit, color: Colors.white, size: 20),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Professional Information
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Work Profession',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00), // Dark yellow/brown
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _professionController,
                            style: const TextStyle(fontSize: 16),
                            textCapitalization: TextCapitalization.words,
                            decoration: _buildInputDecoration(
                              labelText: 'Work Profession',
                              hintText: 'e.g., Software Developer, Designer',
                              prefixIcon: Icons.work_outline,
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your profession';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Experience Dropdown
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Experience',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: _primaryColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            value: _selectedExperience,
                            decoration: _buildInputDecoration(
                              labelText: 'Select your experience',
                              prefixIcon: Icons.timeline_outlined,
                            ),
                            items: _experienceRanges.map((String value) {
                              return DropdownMenuItem<String>(
                                value: value,
                                child: Text(value),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              setState(() {
                                _selectedExperience = newValue!;
                              });
                            },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please select your experience';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Education
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Education',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00), // Dark yellow/brown
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _educationController,
                            style: const TextStyle(fontSize: 16),
                            textCapitalization: TextCapitalization.sentences,
                            decoration: _buildInputDecoration(
                              labelText: 'Education',
                              hintText: 'Enter your education',
                              prefixIcon: Icons.school_outlined,
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your education';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Payment Type
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Payment Type',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00), // Dark yellow/brown
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: DropdownButtonFormField<String>(
                              value: _selectedPaymentType,
                              isExpanded: true,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: Colors.white.withOpacity(0.9), // Slightly transparent white
                                hintText: 'Select payment type',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 16,
                                ),
                              ),
                              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFFFFA000)), // Darker amber
                              dropdownColor: Colors.white,
                              style: const TextStyle(fontSize: 16, color: Colors.black87),
                              items: [
                                DropdownMenuItem(
                                  value: 'hours',
                                  child: Row(
                                    children: const [
                                      Icon(Icons.access_time, size: 20, color: Colors.blue),
                                      SizedBox(width: 12),
                                      Text('Hours'),
                                    ],
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'Month',
                                  child: Row(
                                    children: const [
                                      Icon(Icons.calendar_today, size: 20, color: Colors.blue),
                                      SizedBox(width: 12),
                                      Text('Monthly'),
                                    ],
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'Daily',
                                  child: Row(
                                    children: const [
                                      Icon(Icons.today, size: 20, color: Colors.blue),
                                      SizedBox(width: 12),
                                      Text('Daily'),
                                    ],
                                  ),
                                ),
                              ],
                              onChanged: (value) {
                                setState(() {
                                  _selectedPaymentType = value;
                                });
                              },
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please select payment type';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Payment Charge
                    if (_selectedPaymentType != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedPaymentType == 'hours'
                                  ? 'Hourly Rate'
                                  : _selectedPaymentType == 'Month'
                                      ? 'Monthly Rate'
                                      : 'Daily Rate',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF8B6B00), // Dark yellow/brown
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _paymentChargeController,
                              style: const TextStyle(fontSize: 16),
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: Colors.white.withOpacity(0.9), // Slightly transparent white
                                hintText: 'Enter amount',
                                prefixText: '\$ ',
                                prefixStyle: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF8B6B00), // Dark yellow/brown
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 16,
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your rate';
                                }
                                if (double.tryParse(value) == null) {
                                  return 'Please enter a valid amount';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                    
                    // Skills
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Skills (comma separated)',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00), // Dark yellow/brown
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _skillsController,
                            style: const TextStyle(fontSize: 16),
                            decoration: _buildInputDecoration(
                              labelText: 'Skills',
                              hintText: 'e.g., Flutter, UI/UX, Backend, Design',
                              prefixIcon: Icons.settings,
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your skills';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Location
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Current Location',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _locationController,
                                  style: const TextStyle(fontSize: 16),
                                  textCapitalization: TextCapitalization.words,
                                  readOnly: true,
                                  decoration: _buildInputDecoration(
                                    labelText: 'Location',
                                    hintText: 'Tap to search or use current location',
                                    prefixIcon: Icons.location_on_outlined,
                                  ).copyWith(
                                    suffixIcon: null,
                                  ),
                                  onTap: _showLocationSearch,
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Please select a location';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                decoration: BoxDecoration(
                                  color: _primaryColor,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: _isLoadingLocation
                                    ? const Padding(
                                        padding: EdgeInsets.all(12.0),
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
                                        icon: const Icon(Icons.my_location, color: Colors.white, size: 24),
                                        onPressed: _getCurrentLocation,
                                        tooltip: 'Get current location',
                                      ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    
                    // Password Field
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Password',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00), // Dark yellow/brown
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _passwordController,
                            style: const TextStyle(fontSize: 16),
                            obscureText: _obscurePassword,
                            decoration: _buildInputDecoration(
                              labelText: 'Password',
                              hintText: 'Create a strong password',
                              prefixIcon: Icons.lock_outline,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                  color: _primaryColor,
                                  size: _iconSize,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _obscurePassword = !_obscurePassword;
                                  });
                                },
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter a password';
                              }
                              if (value.length < 6) {
                                return 'Password must be at least 6 characters';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Confirm Password Field
                    Padding(
                      padding: const EdgeInsets.only(bottom: 24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Confirm Password',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8B6B00), // Dark yellow/brown
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _confirmPasswordController,
                            style: const TextStyle(fontSize: 16),
                            obscureText: _obscureConfirmPassword,
                            decoration: _buildInputDecoration(
                              labelText: 'Confirm Password',
                              hintText: 'Confirm your password',
                              prefixIcon: Icons.lock_outline,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureConfirmPassword ? Icons.visibility_off : Icons.visibility,
                                  color: _primaryColor,
                                  size: _iconSize,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _obscureConfirmPassword = !_obscureConfirmPassword;
                                  });
                                },
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please confirm your password';
                              }
                              if (value != _passwordController.text) {
                                return 'Passwords do not match';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    // Register Button
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _register,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Register',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Already have an account
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Already have an account? ',
                          style: TextStyle(color: Colors.grey),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.pushReplacementNamed(context, '/login');
                          },
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Sign In',
                            style: TextStyle(
                              color: Color(0xFFFFC107), // Amber color for icons
                              fontWeight: FontWeight.w600,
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
        },
      ),
    );
  }
}