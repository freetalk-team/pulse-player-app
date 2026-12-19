import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../player/mini_player.dart'; // Import your player widget

class MockPkg {
	static const homepage = "https://www.sipme.io/player";
  static const github = "https://github.com/freetalk-team/pulse-player";
  
  static final List<Contributor> contributors = [
    Contributor("Pavel Patarinski", "pavelp.work@gmail.com"),
  ];

  static final donations = MockDonations();
}

class Contributor {
  final String name;
  final String email;
  Contributor(this.name, this.email);
}

class MockDonations {
  final String bitcoin = "BC1QDP8JCFTZAAGH8D0X59DXGZK8KGL4ER0UUAXPTG";
  final String bitcoinQr = "assets/bt-qr.png"; // Replace with your asset path

	final String githubSponsors = "https://github.com/sponsors/freetalk-team";
  final String buyMeACoffee = "https://buymeacoffee.com/freetalkteam";
  final String stripe = "https://buy.stripe.com/3cIdR26y45REeZm4jcgEg01";
  //final String paypal = "https://paypal.me";
}

class AboutView extends StatelessWidget {
  const AboutView({ super.key });

  @override
  Widget build(BuildContext context) {

		

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          "About", 
          style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 20),

                  // 1. App Icon (Using placeholder icon - replace with Image.asset or SvgPicture.asset)
									Container(
										width: 80,
										height: 80,
										decoration: BoxDecoration(
											color: const Color(0xFF1E1E1E),
											borderRadius: BorderRadius.circular(20),
										),
										child: ClipRRect(
											borderRadius: BorderRadius.circular(20),
											child: Image.asset(
												'assets/icon/icon.png',
												fit: BoxFit.cover,
												errorBuilder: (context, error, stackTrace) {
													// Fallback placeholder if asset isn't loaded correctly yet
													return const Icon(
														Icons.radio_rounded, 
														size: 48, 
														color: Colors.white,
													);
												},
											),
										),
									),

                   
                  const SizedBox(height: 16),
                  
                  // 2. App Title
                  const Text(
                    "Pulse Player",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const Text(
                    "Version 1.0.0",
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 32),

									 Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        onPressed: () => _launchURL(MockPkg.homepage),
                        icon: const Icon(Icons.language_rounded, color: Colors.blueAccent),
                        label: const Text("Website", style: TextStyle(color: Colors.blueAccent)),
                      ),
                      TextButton.icon(
                        onPressed: () => _launchURL(MockPkg.github),
                        icon: const Icon(Icons.code_rounded, color: Colors.blueAccent),
                        label: const Text("GitHub", style: TextStyle(color: Colors.blueAccent)),
                      ),
                    ],
                  ),

									const SizedBox(height: 24),
                  
                  // 3. Description Section
                  _buildSectionTitle("App Description"),
                  const SizedBox(height: 8),

                  RichText(
                    textAlign: TextAlign.justify,
                    text: const TextSpan(
                      style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
                      children: [
                        TextSpan(
                          text: "Pulse Player ",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        TextSpan(
                          text: "is a modern, lightweight media player designed for simplicity, speed, and control. It supports both audio and video playback, allowing you to manage your entire media library in one place.",
                        ),
                      ]
                    )
                  ),
                  
                  const SizedBox(height: 16),
                  const Text(
                    "•  Connect to remote desktop Pulse Player app via Wi-Fi to play/download tracks, albums, and playlists.\n\n"
                    "•  Search online radio station libraries and stream online radio seamlessly.",
                    style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
                  ),
                  const SizedBox(height: 32),
                  
                  // 4. Company Description Section
                  _buildSectionTitle("About the Creator"),
                  const SizedBox(height: 8),

                  RichText(
                    textAlign: TextAlign.justify,
                    text: const TextSpan(
                      style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
                      children: [
                        TextSpan(
                          text: "Freetalk Team ",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        TextSpan(
                          text: "is a small independent IT company focused on building ",
                        ),
                        TextSpan(
                          text: "free and open-source software",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        TextSpan(
                          text: ". Our goal is to create tools that are accessible, transparent, and easy to use.",
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  RichText(
                    textAlign: TextAlign.justify,
                    text: const TextSpan(
                      style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
                      children: [
                        TextSpan(text: "Alongside our own products, we provide "),
                        TextSpan(
                          text: "software development and outsourcing services.",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

									Container(
										width: 80,
										height: 80,
										decoration: BoxDecoration(
											color: const Color(0xFF1E1E1E),
											borderRadius: BorderRadius.circular(20),
										),
										child: ClipRRect(
											borderRadius: BorderRadius.circular(20),
											child: Image.asset(
												'assets/icon/company-icon.png',
												fit: BoxFit.cover,
												errorBuilder: (context, error, stackTrace) {
													// Fallback placeholder if asset isn't loaded correctly yet
													return const Icon(
														Icons.radio_rounded, 
														size: 48, 
														color: Colors.white,
													);
												},
											),
										),
									),
                   
                
                  const SizedBox(height: 32),

									// Contributors Section
                  _buildSectionTitle("Contributors"),
                  const SizedBox(height: 8),
                 
									ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: MockPkg.contributors.length,
                    itemBuilder: (context, index) {
                      final person = MockPkg.contributors[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFF1E1E1E),
                          child: Icon(Icons.person_rounded, color: Colors.white70),
                        ),
                        title: Text(person.name, style: const TextStyle(color: Colors.white, fontSize: 14)),
                        subtitle: Text(person.email, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                        trailing: const Icon(Icons.email_outlined, color: Colors.white30, size: 20),
                        onTap: () => _launchEmail(person.email, person.name),
                      );
                    },
                  ),


                  const SizedBox(height: 32),

                  // Donations Section
                  _buildSectionTitle("Support the Project"),
                  const SizedBox(height: 8),

                  RichText(
                    textAlign: TextAlign.justify,
                    text: const TextSpan(
                      style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
                      children: [
                        TextSpan(
                          text: "Pulse Player ",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        TextSpan(
                          text: "is developed as a free and open-source project. If you find it useful, consider supporting its continued development.\n"
                          "Even small contributions make a big difference. If you can't donate, you can still support us by sharing the project or contributing feedback.",
                        ),
                      ]
                    )
                  ),

                  const SizedBox(height: 16),

									Card(
                    margin: EdgeInsets.zero,
                    color: const Color(0xFF1E1E1E),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey.shade800),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.favorite_rounded, color: Colors.pinkAccent),
                          title: const Text("GitHub Sponsors", style: TextStyle(color: Colors.white, fontSize: 14)),
                          trailing: const Icon(Icons.open_in_new_rounded, color: Colors.white30, size: 18),
                          onTap: () => _launchURL(MockPkg.donations.githubSponsors),
                        ),
                        Divider(height: 1, color: Colors.grey.shade800),
                        ListTile(
                          leading: const Icon(Icons.coffee_rounded, color: Colors.amberAccent),
                          title: const Text("Buy Me a Coffee", style: TextStyle(color: Colors.white, fontSize: 14)),
                          trailing: const Icon(Icons.open_in_new_rounded, color: Colors.white30, size: 18),
                          onTap: () => _launchURL(MockPkg.donations.buyMeACoffee),
                        ),
                        Divider(height: 1, color: Colors.grey.shade800),
                        ListTile(
                          leading: const Icon(Icons.credit_card_rounded, color: Colors.blueAccent),
                          title: const Text("Stripe", style: TextStyle(color: Colors.white, fontSize: 14)),
                          trailing: const Icon(Icons.open_in_new_rounded, color: Colors.white30, size: 18),
                          onTap: () => _launchURL(MockPkg.donations.stripe),
                        ),
                        // Divider(height: 1, color: Colors.slate.shade800),
                        // ListTile(
                        //   leading: const Icon(Icons.payment_rounded, color: Colors.lightBlueAccent),
                        //   title: const Text("PayPal", style: TextStyle(color: Colors.white, fontSize: 14)),
                        //   trailing: const Icon(Icons.open_in_new_rounded, color: Colors.white30, size: 18),
                        //   onTap: () => _launchURL("https://paypal.me"),
                        // ),
                      ],
                    ),
                  ),

									const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E1E),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blueGrey.shade800),
                    ),

										child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          "Bitcoin Donation Address",
                          style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),

												Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF121212),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  MockPkg.donations.bitcoin,
                                  style: const TextStyle(color: Colors.white70, fontSize: 12, fontFamily: 'monospace'),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

														OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: Colors.blueGrey.shade700),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              ),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: MockPkg.donations.bitcoin));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text("Address copied to clipboard!")),
																);
															},
															child: const Text("Copy", style: TextStyle(color: Colors.white, fontSize: 12)),
														)
													]
												),
											
												const SizedBox(height: 20),

												Center(
													child: Container(
														padding: const EdgeInsets.all(12),
														decoration: BoxDecoration(
															color: Colors.white,
															borderRadius: BorderRadius.circular(16),
														),
														child: Image.asset(
															MockPkg.donations.bitcoinQr,
																width: 176, // 44 * 4 matching HTML w-44
																height: 176,
																errorBuilder: (context, error, stackTrace) {
																	return const SizedBox(
																		width: 176,
																		height: 176,
																		child: Center(child: Icon(Icons.qr_code_2_rounded, size: 100, color: Colors.black)),
																	);
																},
														),
													),
												),
											],
										),
									),

									const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          
          // 2. GLOBAL MINI PLAYER (Sits securely ABOVE your custom nav bar)
          SafeArea(
            top: false,
            child: const MiniPlayer(),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

	Future<void> _launchURL(String urlString) async {
    final Uri url = Uri.parse(urlString);
    try {
      // Best practice: Try to launch using system defaults
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw Exception('Could not launch $urlString');
      }
    } catch (e) {
      debugPrint("Error opening URL: $e");
    }
  }

  // Helper utility specifically built to resolve emails native intents cleanly
  Future<void> _launchEmail(String email, String name) async {
    final Uri emailLaunchUri = Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: {
        'subject': 'Pulse Player Inquiry from $name',
      },
    );
    try {
      await launchUrl(emailLaunchUri);
    } catch (e) {
      debugPrint("Error opening email client: $e");
    }
  }
}
