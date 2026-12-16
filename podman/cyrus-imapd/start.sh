source /config/podman/common/common.sh
stop_container cyrus-imapd
directories="/var/spool/imap /var/lib/imap"
for directory in $directories; do
  if [ ! -d $directory ]; then
    mkdir -p $directory
  fi
done
chown 76 /var/spool/imap
chmod 700 /var/spool/imap
chown 76:12 /var/lib/imap
chmod 750 /var/lib/imap
if myrelease 45; then
portargs=''
else
portargs='-p [::]:110:110/tcp -p [::]:143:143/tcp -p [::]:993:993/tcp -p [::]:995:995/tcp'
fi
podman create --replace --network ipv6 --ip6 fd00::5 --ip 10.89.0.5 -p 995:995/tcp -p 993:993/tcp -p 143:143/tcp -p 110:110/tcp $portargs -h $(hostname) \
$label \
-v $gitlocation/etc/imapd.conf:/etc/imapd.conf:ro,z \
-v $gitlocation/etc/cyrus.conf:/etc/cyrus.conf:ro,z \
-v $gitlocation/etc/sasl2:/etc/sasl2:ro,z \
-v /var/lib/imap:/var/lib/imap \
-v /var/spool/imap:/var/spool/imap \
-v $datadir/etc/pki/cyrus-imapd:/etc/pki/cyrus-imapd:ro,z \
-v $datadir/run/saslauthd:/run/saslauthd:z \
--mount=type=bind,src=/dev/log,dst=/dev/log \
--name=cyrus-imapd \
$registry/cyrus-imapd-root:latest 
sleep 3
configure_systemd_service cyrus-imapd
