# powerlevel10k segments for cloud context, computed in pure zsh from the CLIs'
# own config files: no `aws`/`gcloud`/`wrangler` process, no network, so they
# cost microseconds per prompt. (p10k's stock gcloud segment ran
# `gcloud config ...`, ~1.3s of Python, before every new shell's first prompt.)
#
#   cloud_aws  profile + region   AWS_PROFILE & co. (default: "default"), AWS_REGION, ~/.aws/config
#   cloud_gcp  project            CLOUDSDK_CORE_PROJECT, else the active gcloud configuration
#   cloud_cf   account            CLOUDFLARE_ACCOUNT_ID, else account_id from wrangler.toml/json(c)
#                                 in $PWD or a parent; named via cf_account_labels below
#
# Like the stock segments, each is shown only while typing a matching command;
# override POWERLEVEL9K_CLOUD_*_SHOW_ON_COMMAND (unset = always show).

# Cloudflare account id -> label. There's no offline way to get the name, and
# the prompt shouldn't call the API. Unknown ids show their first 8 characters.
typeset -gA cf_account_labels=(
  b8a6047310bbd4b0a0e5374e91089308 personal
  b17b3669e6fa6f853f6bb063082e95a8 acm-uiuc
  d236b76dd344e9e40f824825882c003f agent-fan-club
)

(( ${+POWERLEVEL9K_CLOUD_AWS_SHOW_ON_COMMAND} )) ||
  typeset -g POWERLEVEL9K_CLOUD_AWS_SHOW_ON_COMMAND='aws|awless|cdk|sam|terraform|pulumi|terragrunt'
(( ${+POWERLEVEL9K_CLOUD_GCP_SHOW_ON_COMMAND} )) ||
  typeset -g POWERLEVEL9K_CLOUD_GCP_SHOW_ON_COMMAND='gcloud|gcs|gsutil|bq|terraform|pulumi'
(( ${+POWERLEVEL9K_CLOUD_CF_SHOW_ON_COMMAND} )) ||
  typeset -g POWERLEVEL9K_CLOUD_CF_SHOW_ON_COMMAND='wrangler|cloudflared|flarectl|terraform|pulumi'

# _cl_ini <file> <section> <key>: sets REPLY to the value; status 1 if absent.
function _cl_ini {
  emulate -L zsh -o extended_glob
  REPLY=
  [[ -r $1 ]] || return 1
  local line sec=
  for line in "${(@f)$(<$1)}"; do
    line=${line##[[:space:]]#}
    case $line in
      \[*\]) sec=${${line#\[}%\]} ;;
      *=*)
        if [[ $sec == $2 && ${${line%%=*}%%[[:space:]]#} == $3 ]]; then
          REPLY=${${${line#*=}##[[:space:]]#}%%[[:space:]]#}
          return 0
        fi
        ;;
    esac
  done
  return 1
}

function prompt_cloud_aws {
  local profile=${AWS_SSO_PROFILE:-${AWS_VAULT:-${AWSUME_PROFILE:-${AWS_PROFILE:-${AWS_DEFAULT_PROFILE:-default}}}}}
  local cfg=${AWS_CONFIG_FILE:-$HOME/.aws/config}
  local region=${AWS_REGION:-$AWS_DEFAULT_REGION}
  [[ $profile != default || -r $cfg || -n $region ]] || return
  if [[ -z $region ]]; then
    local sec="profile $profile"
    [[ $profile == default ]] && sec=default
    _cl_ini $cfg $sec region && region=$REPLY
  fi
  p10k segment -b 1 -f 7 -r -i AWS_ICON -t "${profile//\%/%%}${region:+ ${region//\%/%%}}"
}

function prompt_cloud_gcp {
  local dir=${CLOUDSDK_CONFIG:-$HOME/.config/gcloud}
  local project=$CLOUDSDK_CORE_PROJECT name=$CLOUDSDK_ACTIVE_CONFIG_NAME
  if [[ -z $name && -r $dir/active_config ]]; then
    name=$(<$dir/active_config)
    name=${name//[[:space:]]/}
  fi
  [[ -n $project ]] || { _cl_ini $dir/configurations/config_${name:-default} core project && project=$REPLY }
  [[ -n $project ]] || return
  [[ $name == (|default) ]] || project+=" ($name)"
  p10k segment -b 4 -f 7 -i $'\ue7f1' -t "${project//\%/%%}"
}

# Nearest wrangler config at/above $PWD (below $HOME), refreshed on cd.
typeset -g _cl_wrangler=
function _cl_scan {
  emulate -L zsh
  _cl_wrangler=
  local d=$PWD f
  while [[ $d != / && $d != $HOME ]]; do
    for f in $d/wrangler.{toml,jsonc,json}; do
      [[ -r $f ]] && { _cl_wrangler=$f; return }
    done
    d=${d:h}
  done
}

function prompt_cloud_cf {
  local id=$CLOUDFLARE_ACCOUNT_ID
  if [[ -z $id && -n $_cl_wrangler && -r $_cl_wrangler ]]; then
    [[ "$(<$_cl_wrangler)" =~ '"?account_id"?[[:space:]]*[=:][[:space:]]*"([0-9a-f]{32})"' ]] && id=$match[1]
  fi
  [[ -n $id ]] || return
  local label=${cf_account_labels[$id]:-${id[1,8]}}
  p10k segment -b 208 -f 0 -i $'\ue792' -t "${label//\%/%%}"
}

autoload -Uz add-zsh-hook
add-zsh-hook chpwd _cl_scan
_cl_scan
