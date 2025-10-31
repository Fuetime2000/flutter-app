import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fuetime_app/providers/saved_user_provider.dart';
import 'package:fuetime_app/widgets/profile_card.dart';
import 'package:fuetime_app/models/profile.dart';

class SavedUsersScreen extends StatefulWidget {
  const SavedUsersScreen({super.key});

  @override
  _SavedUsersScreenState createState() => _SavedUsersScreenState();
}

class _SavedUsersScreenState extends State<SavedUsersScreen> {
  @override
  void initState() {
    super.initState();
    // Fetch saved users when the screen is initialized
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<SavedUserProvider>(context, listen: false).fetchSavedUsers();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Profiles'),
        centerTitle: true,
      ),
      body: Consumer<SavedUserProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading && provider.savedUsers.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.error != null) {
            return Center(child: Text(provider.error!));
          }

          if (provider.savedUsers.isEmpty) {
            return const Center(
              child: Text(
                'You have no saved profiles.',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            );
          }

          return ListView.builder(
            itemCount: provider.savedUsers.length,
            itemBuilder: (context, index) {
              final Profile profile = provider.savedUsers[index];
              return ProfileCard(
                profile: profile,
                showDistance: true,
              );
            },
          );
        },
      ),
    );
  }
}
