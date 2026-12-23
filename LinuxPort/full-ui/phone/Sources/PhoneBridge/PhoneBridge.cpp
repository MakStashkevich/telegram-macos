#include "PhoneBridge.h"
#include <phonenumbers/phonenumberutil.h>
#include <cstring>

int parse_telegram_phone(const char *text, const char *region, char **formatted, char **country) {
    using namespace i18n::phonenumbers;
    try {
        auto util = PhoneNumberUtil::GetInstance();
        PhoneNumber number;
        if (util->Parse(text,region,&number) != PhoneNumberUtil::NO_PARSING_ERROR) return 0;
        std::string rendered, code;
        util->Format(number,PhoneNumberUtil::INTERNATIONAL,&rendered);
        util->GetRegionCodeForNumber(number,&code);
        *formatted = strdup(rendered.c_str());
        *country = strdup(code.c_str());
        return number.country_code();
    } catch (...) {
        return 0;
    }
}
