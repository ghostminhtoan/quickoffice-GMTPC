use std::fmt::Write as _;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct OdtConfig {
    pub product_id: String,
    pub channel: String,
    pub architecture: String, // "64" or "32"
    pub language: String,     // e.g. "en-us"
    pub pid_key: Option<String>,
    pub excluded_apps: Vec<String>,
    pub source_path: Option<String>,
}

/// Validates a standard 25-character Microsoft product key (XXXXX-XXXXX-XXXXX-XXXXX-XXXXX).
/// Excludes ambiguous characters never used in genuine Microsoft keys (A, E, I, O, U, L, S, 0, 1, 5)
/// only optionally; here we enforce strict 5x5 ASCII alphanumeric format for broad compatibility.
pub fn validate_product_key(raw: &str) -> bool {
    let trimmed = raw.trim().to_ascii_uppercase();
    let groups: Vec<&str> = trimmed.split('-').collect();
    if groups.len() != 5 {
        return false;
    }
    groups
        .iter()
        .all(|g| g.len() == 5 && g.bytes().all(|b| b.is_ascii_alphanumeric()))
}

/// Masks a product key for safe logging/display, preserving only the last 5 characters.
pub fn mask_product_key(raw: &str) -> String {
    let trimmed = raw.trim().to_ascii_uppercase();
    if let Some(last) = trimmed.rsplit('-').next() {
        if last.len() == 5 && trimmed.len() == 29 {
            return format!("XXXXX-XXXXX-XXXXX-XXXXX-{last}");
        }
    }
    "XXXXX-XXXXX-XXXXX-XXXXX-XXXXX".to_string()
}

/// Generates a Microsoft Office Deployment Tool (ODT) configuration.xml string.
pub fn generate_odt_xml(config: &OdtConfig) -> String {
    let mut xml = String::new();
    xml.push_str("<Configuration>\n");
    let _ = write!(
        xml,
        "  <Add OfficeClientEdition=\"{}\" Channel=\"{}\"",
        config.architecture, config.channel
    );
    if let Some(src) = &config.source_path {
        if !src.trim().is_empty() {
            let _ = write!(xml, " SourcePath=\"{}\"", src.trim());
        }
    }
    xml.push_str(">\n");

    let _ = write!(xml, "    <Product ID=\"{}\"", config.product_id);
    if let Some(key) = &config.pid_key {
        let k = key.trim().to_ascii_uppercase();
        if !k.is_empty() {
            let _ = write!(xml, " PIDKEY=\"{k}\"");
        }
    }
    xml.push_str(">\n");
    let _ = writeln!(xml, "      <Language ID=\"{}\" />", config.language);
    for app in &config.excluded_apps {
        let _ = writeln!(xml, "      <ExcludeApp ID=\"{app}\" />");
    }
    xml.push_str("    </Product>\n");
    xml.push_str("  </Add>\n");
    xml.push_str("  <Updates Enabled=\"TRUE\" />\n");
    xml.push_str("  <RemoveMSI />\n");
    xml.push_str("  <Display Level=\"Full\" AcceptEULA=\"TRUE\" />\n");
    xml.push_str("</Configuration>\n");
    xml
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_validate_key_valid_and_invalid() {
        assert!(validate_product_key("ABCDE-12345-FGHIJ-67890-KLMNP"));
        assert!(validate_product_key("abcde-12345-fghij-67890-klmnp"));
        assert!(!validate_product_key("ABCDE-12345-FGHIJ"));
        assert!(!validate_product_key("ABCDE-12345-FGHIJ-67890-KLMN!"));
        assert!(!validate_product_key(""));
    }

    #[test]
    fn test_mask_product_key() {
        assert_eq!(
            mask_product_key("ABCDE-12345-FGHIJ-67890-KLMNP"),
            "XXXXX-XXXXX-XXXXX-XXXXX-KLMNP"
        );
        assert_eq!(mask_product_key("bad"), "XXXXX-XXXXX-XXXXX-XXXXX-XXXXX");
    }

    #[test]
    fn test_generate_odt_xml_contains_pidkey_and_excludes() {
        let cfg = OdtConfig {
            product_id: "ProPlus2024Volume".to_string(),
            channel: "PerpetualVL2024".to_string(),
            architecture: "64".to_string(),
            language: "en-us".to_string(),
            pid_key: Some("ABCDE-12345-FGHIJ-67890-KLMNP".to_string()),
            excluded_apps: vec!["Access".to_string(), "Publisher".to_string()],
            source_path: Some("D:\\OfficeCache".to_string()),
        };
        let xml = generate_odt_xml(&cfg);
        assert!(xml.contains("OfficeClientEdition=\"64\""));
        assert!(xml.contains("Channel=\"PerpetualVL2024\""));
        assert!(xml.contains("SourcePath=\"D:\\OfficeCache\""));
        assert!(xml.contains("PIDKEY=\"ABCDE-12345-FGHIJ-67890-KLMNP\""));
        assert!(xml.contains("<ExcludeApp ID=\"Access\" />"));
        assert!(xml.contains("<ExcludeApp ID=\"Publisher\" />"));
    }
}
