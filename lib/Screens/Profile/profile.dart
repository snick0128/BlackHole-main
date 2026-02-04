import 'package:flutter/material.dart';
import 'package:soul/CustomWidgets/gradient_containers.dart';
import 'package:hive/hive.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:soul/generated/app_localizations.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Determine name (from Hive settings or "Guest")
    String name = Hive.box('settings').get('name', defaultValue: 'Guest') as String;
    
    return GradientContainer(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            "Account", 
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
        ),
        body: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
             // Avatar and Name Section
             Padding(
               padding: const EdgeInsets.symmetric(vertical: 20),
               child: Column(
                 children: [
                   CircleAvatar(
                     radius: 40,
                     backgroundColor: Colors.grey[800],
                     child: Text(
                       name.isNotEmpty ? name[0].toUpperCase() : "G",
                       style: const TextStyle(fontSize: 35, color: Colors.white, fontWeight: FontWeight.bold),
                     ),
                   ),
                   const SizedBox(height: 15),
                   Text(
                     name,
                     style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                   ),
                   const SizedBox(height: 5),
                   GestureDetector(
                     onTap: () {
                         // Mock action
                     },
                     child: Text(
                       "Manage your Soul Account",
                       style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontSize: 14, fontWeight: FontWeight.w500),
                     ),
                   ),
                 ],
               ),
             ),
             
             const Divider(color: Colors.white10),

             // Menu Items
             ListTile(
               leading: const Icon(Icons.account_box_outlined, color: Colors.white),
               title: const Text("Your channel", style: TextStyle(color: Colors.white)),
               onTap: () {}, 
             ),
             ListTile(
               leading: const Icon(Icons.download_done_rounded, color: Colors.white),
               title: const Text("Downloads", style: TextStyle(color: Colors.white)),
               onTap: () {
                 Navigator.pushNamed(context, '/downloads');
               },
             ),
             ListTile(
               leading: const Icon(Icons.history_rounded, color: Colors.white),
               title: const Text("History", style: TextStyle(color: Colors.white)),
               onTap: () {
                 Navigator.pushNamed(context, '/recent');
               },
             ),
             ListTile(
                leading: const Icon(Icons.settings_outlined, color: Colors.white),
                title: const Text("Settings", style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pushNamed(context, '/setting');
                },
             ),
             ListTile(
                leading: const Icon(Icons.help_outline_rounded, color: Colors.white),
                title: const Text("Help and feedback", style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pushNamed(context, '/about');
                },
             ),
             
           ],
         ),
         bottomNavigationBar: Column(
           mainAxisSize: MainAxisSize.min,
           children: [
             const Padding(
               padding: EdgeInsets.only(bottom: 20),
               child: Text(
                 "Soul - Music for the soul within.",
                 style: TextStyle(color: Colors.white70, fontStyle: FontStyle.italic, fontSize: 13),
               ),
             ),
             SizedBox(
               height: 50,
               width: double.infinity,
               child: ElevatedButton(
                 style: ElevatedButton.styleFrom(
                   backgroundColor: const Color(0xFFD32F2F), // Red color
                   foregroundColor: Colors.white,
                   shape: const RoundedRectangleBorder(
                     borderRadius: BorderRadius.zero,
                   ),
                   elevation: 0,
                 ),
                 onPressed: () {
                    final Uri emailLaunchUri = Uri(
                      scheme: 'mailto',
                      path: 'contact@soulapp.com',
                      queryParameters: {
                        'subject': 'Regarding Soul Application'
                      }
                    );
                    launchUrl(emailLaunchUri);
                 },
                 child: const Text("Contact Developer", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
               ),
             ),
           ],
         ),
      ),
    );
  }
}
