# Normalizes advisor_name into advisor_name_normalized so mazda_orders and
# mazda_opportunities can be joined by name even though Salesforce doesn't
# share an advisor id between the two exports (see SPEC.md).
module MazdaAdvisorNameNormalizable
  extend ActiveSupport::Concern

  included do
    before_save :normalize_advisor_name
  end

  class_methods do
    def normalize_advisor_name_value(name)
      return nil if name.blank?

      I18n.transliterate(name).upcase.strip.gsub(/\s+/, ' ')
    end
  end

  private

  def normalize_advisor_name
    self.advisor_name_normalized = self.class.normalize_advisor_name_value(advisor_name)
  end
end
