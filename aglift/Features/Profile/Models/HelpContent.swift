import Foundation

struct FaqEntry {
    let question: String
    let answer: String
}

struct LegalSection {
    let title: String
    let body: String
}

enum LegalDocument {
    case privacyPolicy
    case termsConditions
}

struct LegalContent {
    let title: String
    let intro: String
    let sections: [LegalSection]
}

func faqEntries() -> [FaqEntry] {
    [
        FaqEntry(question: L10n.faqQuestion1, answer: L10n.faqAnswer1),
        FaqEntry(question: L10n.faqQuestion2, answer: L10n.faqAnswer2),
        FaqEntry(question: L10n.faqQuestion3, answer: L10n.faqAnswer3),
        FaqEntry(question: L10n.faqQuestion4, answer: L10n.faqAnswer4),
        FaqEntry(question: L10n.faqQuestion5, answer: L10n.faqAnswer5),
        FaqEntry(question: L10n.faqQuestion6, answer: L10n.faqAnswer6),
        FaqEntry(question: L10n.faqQuestion7, answer: L10n.faqAnswer7),
        FaqEntry(question: L10n.faqQuestion8, answer: L10n.faqAnswer8),
        FaqEntry(question: L10n.faqQuestion9, answer: L10n.faqAnswer9),
        FaqEntry(question: L10n.faqQuestion10, answer: L10n.faqAnswer10),
        FaqEntry(question: L10n.faqQuestion11, answer: L10n.faqAnswer11),
        FaqEntry(question: L10n.faqQuestion12, answer: L10n.faqAnswer12),
        FaqEntry(question: L10n.faqQuestion13, answer: L10n.faqAnswer13),
        FaqEntry(question: L10n.faqQuestion14, answer: L10n.faqAnswer14),
        FaqEntry(question: L10n.faqQuestion15, answer: L10n.faqAnswer15),
        FaqEntry(question: L10n.faqQuestion16, answer: L10n.faqAnswer16),
        FaqEntry(question: L10n.faqQuestion17, answer: L10n.faqAnswer17),
        FaqEntry(question: L10n.faqQuestion18, answer: L10n.faqAnswer18),
        FaqEntry(question: L10n.faqQuestion19, answer: L10n.faqAnswer19),
        FaqEntry(question: L10n.faqQuestion20, answer: L10n.faqAnswer20),
    ]
}

func legalContent(_ document: LegalDocument) -> LegalContent {
    switch document {
    case .privacyPolicy:
        LegalContent(
            title: L10n.privacyPolicy,
            intro: L10n.privacyIntro,
            sections: [
                LegalSection(title: L10n.privacySection1Title, body: L10n.privacySection1Body),
                LegalSection(title: L10n.privacySection2Title, body: L10n.privacySection2Body),
                LegalSection(title: L10n.privacySection3Title, body: L10n.privacySection3Body),
                LegalSection(title: L10n.privacySection4Title, body: L10n.privacySection4Body),
                LegalSection(title: L10n.privacySection5Title, body: L10n.privacySection5Body),
                LegalSection(title: L10n.privacySection6Title, body: L10n.privacySection6Body),
                LegalSection(title: L10n.privacySection7Title, body: L10n.privacySection7Body),
                LegalSection(title: L10n.privacySection8Title, body: L10n.privacySection8Body),
                LegalSection(title: L10n.privacySection9Title, body: L10n.privacySection9Body),
                LegalSection(title: L10n.privacySection10Title, body: L10n.privacySection10Body),
                LegalSection(title: L10n.privacySection11Title, body: L10n.privacySection11Body),
                LegalSection(title: L10n.privacySection12Title, body: L10n.privacySection12Body),
                LegalSection(title: L10n.privacySection13Title, body: L10n.privacySection13Body),
                LegalSection(title: L10n.privacySection14Title, body: L10n.privacySection14Body),
                LegalSection(title: L10n.privacySection15Title, body: L10n.privacySection15Body),
            ]
        )
    case .termsConditions:
        LegalContent(
            title: L10n.termsConditions,
            intro: L10n.termsIntro,
            sections: [
                LegalSection(title: L10n.termsSection1Title, body: L10n.termsSection1Body),
                LegalSection(title: L10n.termsSection2Title, body: L10n.termsSection2Body),
                LegalSection(title: L10n.termsSection3Title, body: L10n.termsSection3Body),
                LegalSection(title: L10n.termsSection4Title, body: L10n.termsSection4Body),
                LegalSection(title: L10n.termsSection5Title, body: L10n.termsSection5Body),
                LegalSection(title: L10n.termsSection6Title, body: L10n.termsSection6Body),
                LegalSection(title: L10n.termsSection7Title, body: L10n.termsSection7Body),
                LegalSection(title: L10n.termsSection8Title, body: L10n.termsSection8Body),
                LegalSection(title: L10n.termsSection9Title, body: L10n.termsSection9Body),
                LegalSection(title: L10n.termsSection10Title, body: L10n.termsSection10Body),
                LegalSection(title: L10n.termsSection11Title, body: L10n.termsSection11Body),
                LegalSection(title: L10n.termsSection12Title, body: L10n.termsSection12Body),
                LegalSection(title: L10n.termsSection13Title, body: L10n.termsSection13Body),
                LegalSection(title: L10n.termsSection14Title, body: L10n.termsSection14Body),
            ]
        )
    }
}
