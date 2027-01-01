import Foundation

extension String {
    /// "1 package", "3 packages": the count with its noun in agreement,
    /// through Foundation's grammar engine. Irregular plurals such as
    /// "formulae" need their own wording.
    ///
    /// The nouns are English whatever the system language is. Automatic
    /// agreement would follow the system and add, say, Turkish endings to
    /// them ("3 packageler").
    public static func count(_ count: Int, _ noun: String) -> String {
        var morphology = Morphology()
        morphology.number = count == 1 ? .singular : .plural
        var inflected = AttributedString(noun)
        inflected.languageIdentifier = "en"
        inflected.inflect = InflectionRule(morphology: morphology)
        return "\(count.formatted()) \(String(inflected.inflected().characters))"
    }
}
