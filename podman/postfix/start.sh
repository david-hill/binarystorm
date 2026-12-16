source /config/podman/common/common.sh
stop_container postfix
directories="active bounce corrupt defer deferred flush hold incoming maildrop pid private public saved trace"
for directory in $directories; do
  if [ ! -d  /var/spool/postfix/$directory ]; then
    mkdir -p /var/spool/postfix/$directory
  fi
done
chown -R 89:90 /var/spool/postfix
if [[ $(hostname) =~ dns01 ]]; then
  postfixargs="-v $gitlocation/etc/postfix/main.cf:/etc/postfix/main.cf:ro,z 
-v $gitlocation/etc/postfix/master.cf:/etc/postfix/master.cf:ro,z \
-v $gitlocation/etc/postfix/virtual.lmdb:/etc/postfix/virtual.lmdb:ro,z"
else
  postfixargs="-v $gitlocation/etc/postfix/backup_mx/main.cf:/etc/postfix/main.cf:ro,z
-v $gitlocation/etc/postfix/backup_mx/master.cf:/etc/postfix/master.cf:ro,z \
-v $gitlocation/etc/postfix/backup_mx/transport.lmdb:/etc/postfix/transport.lmdb:ro,z"
fi

if myrelease 45; then
portargs=''
else
portargs='-p [::]:25:25/tcp -p [::]:587:587/tcp'
fi
podman create --replace --network ipv6 --ip6 fd00::3 --ip 10.89.0.3 -p 25:25/tcp -p 587:587/tcp -h $(hostname) \
$label \
$postfixargs \
-v $gitlocation/etc/imapd.conf:/etc/imapd.conf:ro,z \
-v $gitlocation/etc/aliases.lmdb:/etc/aliases.lmdb:ro,z \
-v $gitlocation/etc/sasl2:/etc/sasl2:ro,z \
-v $datadir/etc/postfix/keys:/etc/postfix/keys:ro,z \
-v /var/spool/postfix:/var/spool/postfix \
-v /var/lib/imap:/var/lib/imap \
-v $datadir/run/saslauthd:/run/saslauthd:z \
--mount=type=bind,src=/dev/log,dst=/dev/log \
--hosts-file $gitlocation/podman/common/hosts \
--name=postfix \
$registry/postfix-root:latest
sleep 3
configure_systemd_service postfix
