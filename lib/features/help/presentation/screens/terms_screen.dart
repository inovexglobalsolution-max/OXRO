import 'package:flutter/material.dart';

import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  static const _intro = [
    'Operated by: OXRO Private Limited, India',
    'Website: oxro.in',
  ];

  static const _sections = <({String heading, String body})>[
    (
      heading: '1. Introduction',
      body:
          'Welcome to OXRO. These Terms & Conditions govern the use of the OXRO mobile application and website, including food ordering, payments, delivery services, and related features.\n\nBy accessing or using OXRO, you agree to these terms and our applicable Privacy Policy and other published policies.',
    ),
    (
      heading: '2. User Eligibility and Accounts',
      body:
          'Users must provide accurate information when registering and placing orders. Customers are responsible for maintaining account security and must not use the platform for fraudulent or unlawful activities.',
    ),
    (
      heading: '3. OXRO Platform Services',
      body:
          'OXRO connects customers with participating restaurants and facilitates food ordering and delivery services in supported locations. Service availability, menus, prices, and delivery times may vary by location.',
    ),
    (
      heading: '4. Restaurant Responsibilities',
      body:
          'Restaurant partners are responsible for food preparation, hygiene, packaging, ingredient information, food quality, and compliance with applicable food safety laws, including relevant FSSAI requirements.',
    ),
    (
      heading: '5. Orders and Confirmation',
      body:
          'Orders are subject to restaurant acceptance, item availability, serviceability, and applicable payment requirements. Customers must verify their selected items, quantities, delivery address, and total payable amount before confirming an order.',
    ),
    (
      heading: '6. Pricing and Payments',
      body:
          'Prices, applicable taxes, delivery charges, platform fees, packaging charges, and other applicable costs will be displayed during checkout.\n\nCustomers must use valid payment methods. Payment processing may involve third-party payment providers.',
    ),
    (
      heading: '7. Order Cancellation Policy',
      body:
          'Customers may request cancellation through the available app feature or customer support.\n\n• Before preparation begins: Cancellation and refunds will be handled according to the applicable policy.\n• After preparation begins: A full refund is not guaranteed. Applicable cancellation charges or deductions may apply if disclosed before cancellation confirmation and permitted by law.\n• After dispatch: Cancellation may be restricted, subject to applicable law and the circumstances of the order.\n• Restaurant cancellation: If the restaurant cannot fulfil an order, an appropriate refund will be provided in accordance with applicable law and OXRO’s refund policy.',
    ),
    (
      heading: '8. Refund Policy',
      body:
          'Refund eligibility depends on the circumstances of the order.\n\nRefunds may be available for eligible cases such as confirmed non-delivery, restaurant cancellation, duplicate payments, missing items, incorrect orders, or verified food quality and safety issues.\n\nApproved refunds will generally be processed through the original payment method where feasible. Processing times may depend on the payment provider or bank.\n\nNothing in this policy excludes refunds or remedies required by applicable law.',
    ),
    (
      heading: '9. Save Food and Reduce Waste',
      body:
          'OXRO is committed to reducing food waste and encouraging responsible food ordering.\n\nCustomers are encouraged to order thoughtfully and avoid unnecessary cancellations after food preparation begins. Where cancellation charges apply, they will be disclosed before confirmation.\n\nOur Mission: Save Food. Reduce Waste. Feed the World.',
    ),
    (
      heading: '10. Delivery Policy',
      body:
          'Customers must provide a correct delivery address and reachable contact details. Delivery times are estimates and may vary due to traffic, weather, restaurant preparation, demand, or other operational circumstances.\n\nCustomers and delivery partners must treat one another respectfully. Delivery issues will be handled through OXRO’s support process.',
    ),
    (
      heading: '11. Offers and Promotions',
      body:
          'Promotional offers, discount codes, and other benefits are subject to their stated validity periods, eligibility criteria, and conditions. Fraudulent use of promotional benefits is prohibited.',
    ),
    (
      heading: '12. Customer Conduct',
      body:
          'Users must not place fraudulent orders, abuse refund processes, interfere with platform operations, misuse personal information, or harass restaurant staff, delivery partners, or other users.\n\nOXRO may take appropriate action against accounts that violate these terms, subject to applicable law.',
    ),
    (
      heading: '13. Privacy and Personal Information',
      body:
          'OXRO collects and processes personal information necessary to provide its services, including account details, contact information, delivery addresses, and order information.\n\nPersonal information will be handled according to OXRO’s Privacy Policy and applicable data protection laws.',
    ),
    (
      heading: '14. Intellectual Property',
      body:
          'The OXRO name, logo, branding, software, application interface, website content, and other proprietary materials belong to OXRO or their respective rights holders. Unauthorised use is prohibited except where permitted by law.',
    ),
    (
      heading: '15. Service Availability',
      body:
          'OXRO aims to maintain reliable services but does not guarantee uninterrupted operation. Services may be temporarily affected by maintenance, technical failures, security incidents, or circumstances beyond reasonable control.',
    ),
    (
      heading: '16. Limitation of Liability',
      body:
          'OXRO’s responsibilities will depend on its role in the transaction, applicable agreements, and applicable law. Nothing in these terms excludes liability or restricts consumer rights where such exclusion or restriction is prohibited by law.',
    ),
    (
      heading: '17. Suspension and Termination',
      body:
          'OXRO may restrict or suspend access for fraud, unlawful activity, security concerns, or material violations of these terms. Such action will be taken in accordance with applicable law.',
    ),
    (
      heading: '18. Changes to These Terms',
      body:
          'OXRO may update these Terms & Conditions to reflect changes in services, business operations, or legal requirements. Updated terms will be published on the platform with an appropriate effective date.',
    ),
    (
      heading: '19. Governing Law',
      body:
          'These Terms & Conditions are governed by the laws of India. Customers retain the right to approach the appropriate consumer commission or other competent authority as permitted by law.',
    ),
    (
      heading: '20. Customer Support and Grievance Redressal',
      body:
          'For questions, complaints, order issues, or refund requests, contact OXRO using the official details below.\n\nCompany: OXRO Private Limited\nSupport Email: info@oxro.in\nRegistered Office: 27/5, Abirami Garden, Chinnathirupathi, Salem-636008\nWebsite: oxro.in\n\nOXRO will handle grievances within the timelines prescribed by applicable law.',
    ),
    (
      heading: '21. Severability',
      body:
          'If any provision of these terms is found invalid or unenforceable, the remaining provisions will continue to apply to the extent permitted by law.',
    ),
    (
      heading: '22. Entire Agreement',
      body:
          'These Terms & Conditions must be read together with OXRO’s Privacy Policy, Refund & Cancellation Policy, and any other applicable policies.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.rs(8),
                vertical: 4,
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.arrow_back,
                      color: OxroColors.charcoal,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'Terms & Conditions',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.font(17),
                        fontWeight: FontWeight.w800,
                        color: OxroColors.charcoal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: const ValueKey('terms_scroll'),
                padding: EdgeInsets.fromLTRB(context.padX, 6, context.padX, 20),
                children: [
                  Container(
                    padding: EdgeInsets.all(context.rs(14)),
                    decoration: BoxDecoration(
                      color: OxroColors.pageBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: OxroColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'OXRO FOOD DELIVERY PLATFORM',
                          style: TextStyle(
                            fontSize: context.font(11),
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                            color: OxroColors.royalBlue,
                          ),
                        ),
                        SizedBox(height: context.rs(4)),
                        Text(
                          'TERMS & CONDITIONS',
                          style: TextStyle(
                            fontSize: context.font(18),
                            fontWeight: FontWeight.w800,
                            color: OxroColors.charcoal,
                          ),
                        ),
                        SizedBox(height: context.rs(6)),
                        for (final line in _intro)
                          Text(
                            line,
                            style: TextStyle(
                              fontSize: context.font(12.5),
                              height: 1.4,
                              color: OxroColors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: context.rs(10)),
                  for (final section in _sections) ...[
                    Padding(
                      padding: EdgeInsets.only(top: context.rs(10)),
                      child: Text(
                        section.heading,
                        style: TextStyle(
                          fontSize: context.font(13.5),
                          fontWeight: FontWeight.w800,
                          color: OxroColors.charcoal,
                        ),
                      ),
                    ),
                    SizedBox(height: context.rs(4)),
                    Text(
                      section.body,
                      style: TextStyle(
                        fontSize: context.font(12.5),
                        height: 1.45,
                        color: OxroColors.muted,
                      ),
                    ),
                  ],
                  SizedBox(height: context.rs(18)),
                  Divider(color: OxroColors.border, height: 1),
                  SizedBox(height: context.rs(12)),
                  Text(
                    'OXRO — Food Delivered, Convenience Redefined.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: context.font(12.5),
                      fontWeight: FontWeight.w800,
                      color: OxroColors.charcoal,
                    ),
                  ),
                  SizedBox(height: context.rs(4)),
                  Text(
                    '© OXRO Private Limited. All rights reserved.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: context.font(11.5),
                      color: OxroColors.muted,
                    ),
                  ),
                  SizedBox(height: context.rs(4)),
                  Text(
                    'Map data © OpenStreetMap contributors · '
                    'Tiles © OpenFreeMap / OpenMapTiles',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: context.font(10),
                      color: OxroColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
