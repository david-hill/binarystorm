source /config/podman/common/common.sh
stop_container php-fpm
if [ ! -d $datadir/run/php-fpm ]; then
  mkdir $datadir/run/php-fpm
fi
if [ ! -d $datadir/var/log/php-fpm ]; then
  mkdir $datadir/var/log/php-fpm
fi
chown 48 $datadir/var/log/php-fpm
mkdir -p $datadir/var/lib/sql
chown -R 48:48 $datadir/var/lib/sql
mkdir -p $datadir/run/saslauthd
if [[ $(hostname) =~ dns01 ]]; then
  volargs="-v $gitlocation/etc/roundcubemail/config.inc.php:/etc/roundcubemail/config.inc.php:ro,z"
else
  volargs="-v $gitlocation/etc/roundcubemail/backup_mx/config.inc.php:/etc/roundcubemail/config.inc.php:ro,z"
fi

podman create --replace --network ipv6 --ip6 fd00::7 --ip 10.89.0.7 \
$label \
-v $datadir/run/php-fpm:/run/php-fpm:z \
-v $datadir/run/saslauthd:/run/saslauthd:z \
-v $gitlocation/etc/php.d:/etc/php.d:ro,z \
-v $gitlocation/etc/php-fpm.d:/etc/php-fpm.d:ro,z \
-v $gitlocation/etc/php-fpm.conf:/etc/php-fpm.conf:ro,z \
-v $gitlocation/etc/php.ini:/etc/php.ini:ro,z \
$volargs \
-v $datadir/var/lib/sql:/var/lib/sql:z \
-v $datadir/var/log/php-fpm:/var/log/php-fpm:z \
-v /etc/pki:/etc/pki:ro \
--mount=type=bind,src=/dev/log,dst=/dev/log \
--name=php-fpm $registry/php-fpm-root:latest
sleep 3
configure_systemd_service php-fpm
