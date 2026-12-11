# Translation helper for the shell scripts that send notifications (POSIX sh).
#   . "${0%/*}/i18n.sh"
#   _t "Screenshot saved"              prints the text in the interface language
#   _t "%1 is not installed" "$name"   %1, %2... are replaced by the arguments
# The language is the one chosen in Settings > User (settings/language.json,
# empty = follow $LANG), the same rule as services/I18n.qml. English is the
# key and the fallback: a missing key or file prints the English text.
# A script outside this folder sets I18N_DIR to the i18n folder first.
: "${I18N_DIR:=${0%/*}/../i18n}"

_i18n_code=""
_i18n_store="${XDG_CONFIG_HOME:-$HOME/.config}/atol/settings/language.json"
[ -r "$_i18n_store" ] && _i18n_code=$(jq -r '.code // empty' "$_i18n_store" 2> /dev/null)
[ -n "$_i18n_code" ] || _i18n_code=${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}
case $_i18n_code in
    pt*) _i18n_code=pt ;;
    es*) _i18n_code=es ;;
    *) _i18n_code=en ;;
esac

_t() {
    _i18n_out=$1
    _i18n_n=1
    shift
    if [ "$_i18n_code" != en ] && [ -r "$I18N_DIR/$_i18n_code.json" ]; then
        _i18n_out=$(jq -r --arg k "$_i18n_out" '.[$k] // $k' "$I18N_DIR/$_i18n_code.json" 2> /dev/null) || _i18n_out=$1
    fi
    for _i18n_arg in "$@"; do
        while :; do
            case $_i18n_out in
                *"%$_i18n_n"*) _i18n_out="${_i18n_out%%"%$_i18n_n"*}$_i18n_arg${_i18n_out#*"%$_i18n_n"}" ;;
                *) break ;;
            esac
        done
        _i18n_n=$((_i18n_n + 1))
    done
    printf '%s' "$_i18n_out"
}
