import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:fuetime_app/models/job_posting.dart';
import 'package:fuetime_app/widgets/loading_indicator.dart';
import 'package:fuetime_app/constants/app_colors.dart';

class CreateJobScreen extends StatefulWidget {
  const CreateJobScreen({super.key});

  @override
  State<CreateJobScreen> createState() => _CreateJobScreenState();
}

class _CreateJobScreenState extends State<CreateJobScreen> with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _budgetController = TextEditingController();
  final _locationController = TextEditingController();
  final _addressController = TextEditingController();
  final _durationController = TextEditingController();
  final _contactPhoneController = TextEditingController();
  final _contactEmailController = TextEditingController();
  
  String _selectedCategory = 'web_development';
  String _budgetType = 'fixed';
  final List<String> _selectedSkills = [];
  final _skillController = TextEditingController();
  bool _isSubmitting = false;
  late List<File> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();
  
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final List<Map<String, String>> categories = [
    {'value': 'web_development', 'label': 'Web Development'},
    {'value': 'mobile_development', 'label': 'Mobile Development'},
    {'value': 'desktop_software', 'label': 'Desktop Software'},
    {'value': 'database_development', 'label': 'Database Development'},
    {'value': 'api_development', 'label': 'API Development'},
    {'value': 'devops', 'label': 'DevOps & Cloud'},
    {'value': 'cybersecurity', 'label': 'Cybersecurity'},
    {'value': 'data_science', 'label': 'Data Science & Analytics'},
    {'value': 'machine_learning', 'label': 'Machine Learning & AI'},
    {'value': 'blockchain', 'label': 'Blockchain'},
    {'value': 'game_development', 'label': 'Game Development'},
    {'value': 'ecommerce', 'label': 'E-commerce Solutions'},
    {'value': 'cms_development', 'label': 'CMS Development'},
    {'value': 'ui_ux_design', 'label': 'UI/UX Design'},
    {'value': 'graphic_design', 'label': 'Graphic Design'},
    {'value': 'digital_marketing', 'label': 'Digital Marketing'},
    {'value': 'seo_specialist', 'label': 'SEO Specialist'},
    {'value': 'content_writing', 'label': 'Content Writing'},
    {'value': 'copywriting', 'label': 'Copywriting'},
    {'value': 'technical_writing', 'label': 'Technical Writing'},
    {'value': 'video_editing', 'label': 'Video Editing'},
    {'value': 'animation', 'label': 'Animation'},
    {'value': 'quality_assurance', 'label': 'Quality Assurance'},
    {'value': 'project_management', 'label': 'Project Management'},
    {'value': 'business_analysis', 'label': 'Business Analysis'},
    {'value': 'consulting', 'label': 'IT Consulting'},
    {'value': 'system_administration', 'label': 'System Administration'},
    {'value': 'networking', 'label': 'Networking'},
    {'value': 'cloud_architecture', 'label': 'Cloud Architecture'},
    {'value': 'other', 'label': 'Other'},
  ];

  final List<String> skillSuggestions = [
    'Flutter', 'React', 'Node.js', 'Python', 'JavaScript',
    'UI/UX', 'Graphic Design', 'Content Writing', 'SEO',
    'Social Media', 'Accounting', 'Legal', 'Marketing'
  ];

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOut,
    ));
    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _budgetController.dispose();
    _locationController.dispose();
    _addressController.dispose();
    _durationController.dispose();
    _contactPhoneController.dispose();
    _contactEmailController.dispose();
    _skillController.dispose();
    _selectedImages.clear();
    super.dispose();
  }

  Future<void> _pickImages() async {
    try {
      final List<XFile>? pickedFiles = await _picker.pickMultiImage(
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 85,
      );
      
      if (pickedFiles != null) {
        setState(() {
          _selectedImages.addAll(pickedFiles.map((file) => File(file.path)).toList());
          // Limit to 5 images
          if (_selectedImages.length > 5) {
            _selectedImages = _selectedImages.sublist(0, 5);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Maximum of 5 images allowed')),
            );
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to pick images: $e')),
      );
    }
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    // Validate skills
    if (_selectedSkills.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one required skill')),
      );
      return;
    }

    // Validate images
    if (_selectedImages.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one image')),
      );
      return;
    }

    // Parse the budget, removing any commas for thousands separators
    final budgetText = _budgetController.text.replaceAll(',', '');
    final budget = double.tryParse(budgetText);
    
    // Additional validation for budget
    if (budget == null || budget <= 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid positive amount')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      // Create the job posting
      final newJob = JobPosting(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: _titleController.text,
        description: _descriptionController.text,
        category: _selectedCategory,
        budget: budget,
        budgetType: _budgetType,
        location: _locationController.text,
        address: _addressController.text.isNotEmpty ? _addressController.text : null,
        duration: _durationController.text.isNotEmpty ? _durationController.text : null,
        skillsRequired: _selectedSkills,
        contactPhone: _contactPhoneController.text.isNotEmpty ? _contactPhoneController.text : null,
        contactEmail: _contactEmailController.text,
        clientId: 'current_user_id', // Replace with actual user ID
        status: 'open',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        // We'll handle images separately in the API call
        images: _selectedImages.isNotEmpty ? List.filled(_selectedImages.length, '') : null,
      );

      // Save the job posting with images
      final jobProvider = context.read<JobPostingProvider>();
      final createdJob = await jobProvider.createJobPosting(
        newJob,
        images: _selectedImages.isNotEmpty ? _selectedImages : null,
      );

      if (!mounted) return;

      if (createdJob != null) {
        // Check if images were uploaded but not returned
        final hasUploadedImages = _selectedImages.isNotEmpty;
        final hasImageUrls = createdJob.images != null && createdJob.images!.isNotEmpty;
        
        if (hasUploadedImages && !hasImageUrls) {
          // Show warning about images
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Job posted successfully!',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '⚠️ Note: Images uploaded but not visible yet. Backend needs to be configured to return image URLs.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 5),
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                hasImageUrls 
                  ? 'Job posted successfully with ${createdJob.images!.length} image(s)!' 
                  : 'Job posted successfully!',
              ),
              backgroundColor: AppColors.success,
            ),
          );
        }
        Navigator.pop(context, createdJob);
      } else {
        throw Exception('Failed to create job posting');
      }
    } catch (e) {
      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Failed to post job. Please try again.'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _addSkill() {
    final skill = _skillController.text.trim();
    if (skill.isNotEmpty && !_selectedSkills.contains(skill)) {
      setState(() {
        _selectedSkills.add(skill);
        _skillController.clear();
      });
    }
  }

  void _removeSkill(String skill) {
    setState(() {
      _selectedSkills.remove(skill);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.primaryColor, AppColors.primaryLight],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        title: const Text(
          'Post a Job',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12, top: 8, bottom: 8),
            child: ElevatedButton.icon(
              onPressed: _isSubmitting ? null : _submitForm,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle, size: 18),
              label: Text(_isSubmitting ? 'Posting...' : 'Post'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primaryColor,
                elevation: 2,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
        ],
      ),
      body: _isSubmitting
          ? const Center(child: LoadingIndicator())
          : FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header Section
                        _buildSectionHeader(
                          icon: Icons.work_outline,
                          title: 'Job Details',
                          subtitle: 'Tell us about the job you want to post',
                        ),
                        const SizedBox(height: 20),

                        // Title
                        _buildPremiumTextField(
                          controller: _titleController,
                          label: 'Job Title',
                          hint: 'e.g., Website Development',
                          icon: Icons.title,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter a job title';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),

                        // Description
                        _buildPremiumTextField(
                          controller: _descriptionController,
                          label: 'Job Description',
                          hint: 'Describe the job in detail...',
                          icon: Icons.description,
                          maxLines: 5,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter a job description';
                            }
                            if (value.length < 30) {
                              return 'Description should be at least 30 characters long';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),

                        // Category
                        _buildPremiumCard(
                          child: DropdownButtonFormField<String>(
                            value: _selectedCategory,
                            decoration: InputDecoration(
                              labelText: 'Category',
                              labelStyle: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.primaryColor, width: 2),
                              ),
                              prefixIcon: const Icon(Icons.category, color: AppColors.primaryColor),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            items: categories.map((category) {
                              return DropdownMenuItem(
                                value: category['value'],
                                child: Text(category['label']!),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() {
                                  _selectedCategory = value;
                                });
                              }
                            },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please select a category';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Budget Section Header
                        _buildSectionHeader(
                          icon: Icons.payments_outlined,
                          title: 'Budget & Pricing',
                          subtitle: 'Set your budget expectations',
                        ),
                        const SizedBox(height: 20),

                        // Budget Type
                        _buildPremiumCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Budget Type',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: SegmentedButton<String>(
                                  segments: const [
                                    ButtonSegment(
                                      value: 'fixed',
                                      label: Text('Fixed Price'),
                                      icon: Icon(Icons.attach_money, size: 18),
                                    ),
                                    ButtonSegment(
                                      value: 'hourly',
                                      label: Text('Hourly Rate'),
                                      icon: Icon(Icons.schedule, size: 18),
                                    ),
                                  ],
                                  selected: {_budgetType},
                                  onSelectionChanged: (Set<String> selection) {
                                    setState(() {
                                      _budgetType = selection.first;
                                    });
                                  },
                                  style: ButtonStyle(
                                    backgroundColor: MaterialStateProperty.resolveWith<Color>(
                                      (Set<MaterialState> states) {
                                        if (states.contains(MaterialState.selected)) {
                                          return AppColors.primaryColor;
                                        }
                                        return Colors.white;
                                      },
                                    ),
                                    foregroundColor: MaterialStateProperty.resolveWith<Color>(
                                      (Set<MaterialState> states) {
                                        if (states.contains(MaterialState.selected)) {
                                          return Colors.white;
                                        }
                                        return AppColors.textPrimary;
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Budget
                        _buildPremiumCard(
                          child: TextFormField(
                            controller: _budgetController,
                            decoration: InputDecoration(
                              labelText: _budgetType == 'fixed' ? 'Budget Amount' : 'Hourly Rate',
                              labelStyle: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                              hintText: _budgetType == 'fixed' ? 'Enter amount (e.g., 10,000)' : 'Enter hourly rate (e.g., 500)',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.primaryColor, width: 2),
                              ),
                              prefixIcon: Container(
                                margin: const EdgeInsets.all(12),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  '₹',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primaryColor,
                                  ),
                                ),
                              ),
                              suffixText: _budgetType == 'fixed' ? 'total' : '/hr',
                              suffixStyle: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            keyboardType: TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [
                              TextInputFormatter.withFunction((oldValue, newValue) {
                                if (newValue.text.isEmpty) return newValue;
                                
                                // Remove all non-digit characters
                                final cleanText = newValue.text.replaceAll(RegExp(r'[^\d]'), '');
                                
                                // Parse to number
                                final number = int.tryParse(cleanText) ?? 0;
                                
                                // Format with thousands separators
                                final formatter = NumberFormat('#,##0', 'en_IN');
                                final newText = formatter.format(number);
                                
                                return TextEditingValue(
                                  text: newText,
                                  selection: TextSelection.collapsed(offset: newText.length),
                                );
                              }),
                            ],
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter a budget';
                              }
                              // Remove all non-digit characters before parsing
                              final cleanValue = value.replaceAll(RegExp(r'[^\d]'), '');
                              final budget = double.tryParse(cleanValue);
                              if (budget == null || budget <= 0) {
                                return 'Please enter a valid positive amount';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Location Section Header
                        _buildSectionHeader(
                          icon: Icons.location_on_outlined,
                          title: 'Location & Duration',
                          subtitle: 'Where and when will the work happen',
                        ),
                        const SizedBox(height: 20),

                        // Location
                        _buildPremiumTextField(
                          controller: _locationController,
                          label: 'Location',
                          hint: 'e.g., New York, NY',
                          icon: Icons.location_on,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter a location';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),

                        // Address
                        _buildPremiumTextField(
                          controller: _addressController,
                          label: 'Address *',
                          hint: 'Full address for the job',
                          icon: Icons.home,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter an address';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),

                        // Duration
                        _buildPremiumTextField(
                          controller: _durationController,
                          label: 'Duration *',
                          hint: 'e.g., 2 weeks, 1 month',
                          icon: Icons.schedule,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter the job duration';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),

                        // Image Upload Section
                        _buildSectionHeader(
                          icon: Icons.image_outlined,
                          title: 'Visual Assets *',
                          subtitle: 'Add at least one image to showcase your project (Max 5)',
                        ),
                        const SizedBox(height: 20),

                        _buildPremiumCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Image upload button
                              InkWell(
                                onTap: _pickImages,
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(32),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryColor.withOpacity(0.05),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.primaryColor.withOpacity(0.3),
                                      width: 2,
                                      style: BorderStyle.solid,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryColor.withOpacity(0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.cloud_upload_outlined,
                                          size: 40,
                                          color: AppColors.primaryColor,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      const Text(
                                        'Tap to upload images',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'PNG, JPG up to 5 images',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      if (_selectedImages.isNotEmpty) ...[
                                        const SizedBox(height: 12),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: AppColors.success.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            '${_selectedImages.length} image${_selectedImages.length > 1 ? 's' : ''} selected',
                                            style: const TextStyle(
                                              color: AppColors.success,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              // Selected images grid
                              if (_selectedImages.isNotEmpty) ...[
                                const SizedBox(height: 16),
                                SizedBox(
                                  height: 120,
                                  child: ListView.builder(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: _selectedImages.length,
                                    itemBuilder: (context, index) {
                                      return Padding(
                                        padding: const EdgeInsets.only(right: 12.0),
                                        child: Stack(
                                          children: [
                                            Container(
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(12),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black.withOpacity(0.1),
                                                    blurRadius: 8,
                                                    offset: const Offset(0, 2),
                                                  ),
                                                ],
                                              ),
                                              child: ClipRRect(
                                                borderRadius: BorderRadius.circular(12),
                                                child: Image.file(
                                                  _selectedImages[index],
                                                  width: 120,
                                                  height: 120,
                                                  fit: BoxFit.cover,
                                                ),
                                              ),
                                            ),
                                            Positioned(
                                              top: 6,
                                              right: 6,
                                              child: GestureDetector(
                                                onTap: () => _removeImage(index),
                                                child: Container(
                                                  padding: const EdgeInsets.all(6),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.error,
                                                    shape: BoxShape.circle,
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: Colors.black.withOpacity(0.2),
                                                        blurRadius: 4,
                                                      ),
                                                    ],
                                                  ),
                                                  child: const Icon(
                                                    Icons.close,
                                                    color: Colors.white,
                                                    size: 16,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                    
                        // Skills Section
                        _buildSectionHeader(
                          icon: Icons.star_outline,
                          title: 'Required Skills',
                          subtitle: 'What skills are needed for this job',
                        ),
                        const SizedBox(height: 20),

                        _buildPremiumCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Selected Skills
                              if (_selectedSkills.isNotEmpty) ...[
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _selectedSkills.map((skill) {
                                    return Container(
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [AppColors.primaryColor, AppColors.primaryLight],
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppColors.primaryColor.withOpacity(0.3),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(20),
                                          onTap: () {},
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  skill,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                GestureDetector(
                                                  onTap: () => _removeSkill(skill),
                                                  child: const Icon(
                                                    Icons.close,
                                                    size: 18,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 16),
                              ],

                              // Add Skill
                              TextFormField(
                                controller: _skillController,
                                decoration: InputDecoration(
                                  hintText: 'Type a skill and press enter',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: AppColors.border),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: AppColors.border),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: AppColors.primaryColor, width: 2),
                                  ),
                                  suffixIcon: IconButton(
                                    icon: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: const BoxDecoration(
                                        color: AppColors.primaryColor,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.add,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                    onPressed: _addSkill,
                                  ),
                                  filled: true,
                                  fillColor: Colors.white,
                                ),
                                onFieldSubmitted: (_) => _addSkill(),
                              ),
                              const SizedBox(height: 16),

                              // Skill Suggestions
                              if (skillSuggestions.isNotEmpty) ...[
                                const Text(
                                  'Suggestions:',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: skillSuggestions
                                      .where((skill) => !_selectedSkills.contains(skill))
                                      .map((skill) => ActionChip(
                                            label: Text(skill),
                                            onPressed: () {
                                              setState(() {
                                                if (!_selectedSkills.contains(skill)) {
                                                  _selectedSkills.add(skill);
                                                }
                                              });
                                            },
                                            backgroundColor: AppColors.primaryColor.withOpacity(0.1),
                                            labelStyle: const TextStyle(
                                              color: AppColors.primaryColor,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            side: BorderSide(
                                              color: AppColors.primaryColor.withOpacity(0.3),
                                            ),
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          ))
                                      .toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: 16,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'This information will be visible to applicants',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Contact Section
                        _buildSectionHeader(
                          icon: Icons.contact_phone_outlined,
                          title: 'Contact Information',
                          subtitle: 'How applicants can reach you',
                        ),
                        const SizedBox(height: 20),

                        // Phone
                        _buildPremiumTextField(
                          controller: _contactPhoneController,
                          label: 'Phone *',
                          hint: 'e.g., +1234567890',
                          icon: Icons.phone,
                          keyboardType: TextInputType.phone,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter a phone number';
                            }
                            // Basic phone number validation (can be enhanced with regex)
                            if (value.length < 8) {
                              return 'Please enter a valid phone number';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),

                        // Email
                        _buildPremiumTextField(
                          controller: _contactEmailController,
                          label: 'Email *',
                          hint: 'e.g., contact@example.com',
                          icon: Icons.email,
                          keyboardType: TextInputType.emailAddress,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter an email address';
                            }
                            if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
                              return 'Please enter a valid email address';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 32),

                        // Submit Button
                        Container(
                          width: double.infinity,
                          height: 56,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppColors.primaryColor, AppColors.primaryLight],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primaryColor.withOpacity(0.4),
                                blurRadius: 12,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: _isSubmitting ? null : _submitForm,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: _isSubmitting
                                ? const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2.5,
                                        ),
                                      ),
                                      SizedBox(width: 12),
                                      Text(
                                        'Posting Job...',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  )
                                : const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.rocket_launch,
                                        color: Colors.white,
                                        size: 24,
                                      ),
                                      SizedBox(width: 12),
                                      Text(
                                        'Post Job',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primaryColor.withOpacity(0.1),
            AppColors.primaryLight.withOpacity(0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primaryColor.withOpacity(0.2),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primaryColor,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryColor.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumCard({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }

  Widget _buildPremiumTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
          hintText: hint,
          hintStyle: TextStyle(
            color: AppColors.textSecondary.withOpacity(0.6),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.primaryColor, width: 2),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.error),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.error, width: 2),
          ),
          prefixIcon: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: AppColors.primaryColor,
              size: 20,
            ),
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
        validator: validator,
      ),
    );
  }
}
