const String termsVersion = '1.0';
const String legalLastUpdated = 'December 2026';

const String legalDraftNotice =
    'Draft for product review — pending legal review. Replace before release.';

class LegalSection {
  const LegalSection(this.title, this.body);

  final String title;
  final String body;
}

class LegalDocument {
  const LegalDocument({
    required this.id,
    required this.title,
    required this.sections,
  });

  final String id;
  final String title;
  final List<LegalSection> sections;
}

const LegalDocument termsDocument = LegalDocument(
  id: 'terms',
  title: 'Terms and Conditions',
  sections: [
    LegalSection(
      '1. Acceptance of Terms',
      'By creating an account or accessing StillCraft, you agree to be bound by '
          'these terms and all applicable laws. If you do not agree with any part '
          'of these terms, you may not use the studio workspace or export services.',
    ),
    LegalSection(
      '2. Creative Content & Licensing',
      'You retain ownership and copyright of the thumbnails, typography layouts '
          'and media assets you create or upload. StillCraft claims no ownership '
          'over your exported compositions and grants you a licence to publish '
          'them commercially.',
    ),
    LegalSection(
      '3. Account & Privacy',
      'We collect only the essential account details and project metadata '
          'required to sync your compositions across devices. Your unpublished '
          'drafts remain private and are never used to train external models.',
    ),
    LegalSection(
      '4. Service Availability & Updates',
      'StillCraft is refined continuously. These terms may be updated '
          'periodically and material changes will be communicated in the app '
          'before they take effect.',
    ),
    LegalSection(
      '5. Acceptable Use',
      'You may not use StillCraft to create or distribute unlawful, harmful or '
          'infringing content. Access may be suspended for abuse of the service '
          'or of connected generation providers.',
    ),
  ],
);

const LegalDocument privacyDocument = LegalDocument(
  id: 'privacy',
  title: 'Privacy Policy',
  sections: [
    LegalSection(
      '1. Data We Store',
      'StillCraft stores your name, email address, authentication provider, '
          'account creation time and terms acceptance record. Project content '
          'and reference images are stored only when you choose to upload them.',
    ),
    LegalSection(
      '2. Authentication',
      'Sign-in is handled by Firebase Authentication. Passwords are never '
          'stored by StillCraft. Google sign-in uses Google identity tokens.',
    ),
    LegalSection(
      '3. Storage & Access',
      'Application records are stored in Supabase with row-level security so '
          'that each account can only read and modify its own data.',
    ),
    LegalSection(
      '4. Images & Generation',
      'Images you submit for generation are processed by the configured image '
          'provider solely to produce your requested results.',
    ),
    LegalSection(
      '5. Your Choices',
      'You can delete projects and sign out at any time. Account deletion and '
          'data export are handled through support until self-service tools ship.',
    ),
  ],
);
