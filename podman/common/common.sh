creation_date=$(date '+%Y%m%d%H%M%S')
tmp=$(mktemp -d)
include="var/cache/dnf var/lib/dnf usr/share/man usr/share/doc usr/lib/.build-id var/log/dnf var/log/hawkey usr/share/licenses usr/share/X11 usr/lib/systemd usr/lib/rpm usr/lib/tmpfiles.d usr/share/dbus-1 etc/yum.repos.d etc/dnf etc/systemd etc/tpm2-tss run/systemd usr/lib/sysimage/rpm var/log/dnf.rpm.log var/log/dnf.log var/log/dnf.librepo.log var/log/hawkey.log"
registry=registry.davidchill.ca:5000
label='--label io.containers.autoupdate=registry'
scriptlocation=$(echo $0 | xargs dirname)
datadir="/data"
gitlocation="/config"
decompressargs='xf'
compressargs='zcf'
procname=$(pwd | xargs basename)

function stop_container {
  service=$1
  if $( podman ps -f name=$service | grep -q $service); then
    if $( systemctl is-active --quiet container-$service ); then
      systemctl stop container-$service
    else
      podman stop $service > /dev/null
      podman rm $service > /dev/null
    fi
  fi
}
function configure_systemd_service {
  service=$1
  podman generate systemd --new --files --name $service > /dev/null 2>&1
  cp *.service /etc/systemd/system
  systemctl daemon-reload
  systemctl enable container-$service
  systemctl restart container-$service
  }
function myrelease {
  version=$1
  release=$(cat /etc/redhat-release)
  if [[ $release =~ $version ]]; then
    return 0
  else
    return 1;
  fi
}
function cleanup_root {
  if [ ! -z $tmp ]; then
    for rmpath in $include; do
      rm -rf $tmp/$rmpath
    done
  fi
}

function install_required_packages {
  rpm -qi shadow-utils >/dev/null
  if [ $? -ne 0 ]; then
    yum install -y shadow-utils | tee -a $scriptlocation/install.out
  fi
}

function install_epel_repo {
  rpm -qi epel-release > /dev/null
  if [ $? -ne 0 ]; then
    rpm -i https://dl.fedoraproject.org/pub/epel/epel-release-latest-10.noarch.rpm 2>/dev/null 1>/dev/null
  fi
}

function pre_amavisd {
  install_epel_repo
}
function pre_clamd {
  install_epel_repo
}
function pre_freshclam {
  install_epel_repo
}
function pre_httpd {
  install_epel_repo
}
function pre_named {
  install_epel_repo
}
function pre_opendkim {
  install_epel_repo
}
function pre_php-fpm {
  install_epel_repo
}
function pre_sa-update {
  install_epel_repo
}

function prepare_chroot {
  if [ ! -d $tmp/proc ]; then
    mkdir -p $tmp/proc
  fi
  mount --bind /proc $tmp/proc
  if [ ! -d $tmp/sys ]; then
    mkdir -p $tmp/sys
  fi
  mount --bind /sys $tmp/sys
}
function remove_chroot {
  umount $tmp/proc
  umount $tmp/sys
}
function build_container {
  changed=0
  update=0
  install=0
  set -o pipefail
  if declare -F pre_$service > /dev/null; then
    pre_$service
  fi
  if [ -e $scriptlocation/${service}-root-diff.tgz ]; then
    tar $decompressargs $scriptlocation/${service}-root-diff.tgz -C $tmp | tee $scriptlocation/install.out
    tar $decompressargs $scriptlocation/${service}-root.tgz -C $tmp | tee -a $scriptlocation/install.out
    prepare_chroot
    cp /config/podman/common/etc/yum.repos.d/*.repo /etc/yum.repos.d
    yum check-update -q --installroot=$tmp | tee -a $scriptlocation/install.out
    if [ $? -ne 0 ]; then
      yum update -y --installroot=$tmp --nogpgcheck | tee -a $scriptlocation/install.out
      update=1
    else
      echo "No new updates" | tee -a $scriptlocation/install.out
    fi
  else
    prepare_chroot
    cp /config/podman/common/etc/yum.repos.d/*.repo /etc/yum.repos.d
    yum install -y --installroot=$tmp --nogpgcheck setup util-linux | tee $scriptlocation/install.out
    cp /config/podman/common/etc/yum.repos.d/*.repo $tmp/etc/yum.repos.d
    yum install -y --installroot=$tmp --nogpgcheck $packages | tee -a $scriptlocation/install.out
    install=1
  fi
  if [[ $install -ne 0 ]] || [[ $update -ne 0 ]]; then
    if [[ $decompressargs =~ v ]]; then
      find $tmp | tee -a $scriptlocation/install.out
    fi
    changed=1
    if declare -F customize_$service > /dev/null; then
      customize_$service
    fi
    remove_chroot
    tar $compressargs $scriptlocation/${service}-root-diff.tgz -C $tmp $include | tee -a $scriptlocation/install.out
    cleanup_root
    tar $compressargs $scriptlocation/${service}-root.tgz -C $tmp . | tee -a $scriptlocation/install.out
  else
    remove_chroot
  fi
  rm -rf $tmp
  set +o pipefail
  exit $changed
}

function customize_freshclam {
  install_required_packages
  chroot $tmp groupmod -g 993 virusgroup | tee -a $scriptlocation/install.out
  chroot $tmp useradd -u 995 amavis | tee -a $scriptlocation/install.out
}

function customize_amavisd {
  install_required_packages
  chroot $tmp groupmod -g 993 virusgroup | tee -a $scriptlocation/install.out
  chroot $tmp usermod -u 993 clamscan  | tee -a $scriptlocation/install.out
  chroot $tmp usermod -a -u 995 -G virusgroup amavis  | tee -a $scriptlocation/install.out
  chroot $tmp find / -uid 998  -exec chown 995 {} \; | tee -a $scriptlocation/install.out
}

function customize_clamd {
  install_required_packages
  chroot $tmp groupmod -g 993 virusgroup | tee -a $scriptlocation/install.out
  chroot $tmp useradd -u 995 amavis | tee -a $scriptlocation/install.out
}
function customize_sa-update {
  install_required_packages
  chroot $tmp cp /usr/share/spamassassin/sa-update.cron /etc/cron.daily/sa-update
  sed -i 's/#SAUPDATE=yes/SAUPDATE=yes/' $tmp/etc/sysconfig/sa-update
  chroot $tmp usermod -a -G virusgroup amavis  | tee -a $scriptlocation/install.out
}

function customize_builddcc {
#  cp builddcc.sh $tmp/
#  cp dcc.spec $tmp/
  cp macros $tmp/root/.rpmmacros
}
function import_container {
  install_required_packages
  podman import --change "$entrypoint" $scriptlocation/${service}-root.tgz ${service}-root:$creation_date | tee -a $scriptlocation/import.out
}
