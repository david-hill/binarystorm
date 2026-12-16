source /config/podman/common/common.sh
stop_container sa-update
if [ ! -d $datadir/var/lib/spamassassin ]; then
  mkdir -p $datadir/var/lib/spamassassin
fi
podman create --replace -h $(hostname) --network ipv6 --ip6 fd00::11 --ip 10.89.0.11 \
$label \
-v $gitlocation/etc/mail/spamassassin/local.cf:/etc/mail/spamassassin/local.cf:ro,z \
-v $datadir/var/lib/spamassassin:/var/lib/spamassassin:z \
-v /var/spool/postfix:/var/spool/postfix \
--mount=type=bind,src=/dev/log,dst=/dev/log \
--hosts-file $gitlocation/podman/common/hosts \
--name=sa-update \
$registry/sa-update-root:latest
sleep 3
configure_systemd_service sa-update
