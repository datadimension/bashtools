#!/usr/bin/env bash

#installs nginx
function nginx-install() {
  sudo apt -y install nginx
  #clear default files
  sudo rm /etc/nginx/sites-enabled/default
  sudo rm /etc/nginx/sites-available/default
  sudo rm /var/www/html/index.nginx-debian.html
  sudo mkdir -p /var/www/html
  sudo mkdir -p /var/www/certs
  php-install
  net-firewall start
}

# restart nginx and php completely
function nginx-restart() {
  echo-b "Nginx RESTART"
  read -p "y/n?" -t 10 input
  if [ "$input" == "n" ]; then
    return 0
  fi
  fsys-securerepo $www_repofocus
  clear
  echo-hr
  php-stop
  nginx-stop
  echo-hr
  php-start
  nginx-start
  echo-now
  echo-hr
}

#stops nginx
function nginx-stop() {
  echo-b "Stopping NGINX"
  sudo service nginx stop
  sudo pkill -f nginx &
  sudo logrotate -f /etc/logrotate.d/nginx
}

#starts nginx
function nginx-start() {
  echo-b "Starting NGINX"
  sudo service nginx start
  if [ -e /var/run/nginx.pid ]; then
    sudo /etc/init.d/cron start
    echo "finished restart"
  else
    echo "NGINX FAIL"
    sudo nginx -t
    #20261230 correct to log error log-nginxerror
  fi
}

function nginx-deploylocalserveradmin() {
  sudo chown datadimension:www-data /etc/nginx/sites-enabled
  git-repo_install localserveradmin
}

#deprecated in favour of installing localserveradmin by defaul  installs an nginx test page to check server is operational
function nginx-testadd() {
  sudo cp -R ~/bashtools/templates/nginx/nginxtest /var/www/html
  sudo chown -R $USER:www-data /var/www/html/nginxtest

  #create test block so nginx can read it
  nginx-setserverblock nginxtest sslselfsigned
  #20250110 php ~/bashtools/php_helpers/nginx/serverblock.php
  #20250110 sudo mv /home/$USER/bashtoolscfg/tmp/serverblock_nginxtest /etc/nginx/sites-enabled/nginxtest
  #20250110 sudo chown root:www-data /etc/nginx/sites-enabled/nginxtest

  echo "Now go to your local hosts file (we moved it to C:\www"
  echo "and add lines as appropriate for local browser address entry"
  echo "$ipaddr    nginxtest.$serverid.com"
  echo "then open Windows cmd and run ipconfig /flushdns"
  echo "and the test server should show online with"
  echo nginxtest.$serverid.com
}

#remove the nginx test site
function nginx-testremove() {
  echo "Nginx test removed"
}

function nginx-testfunc() {
  reponame=$www_repofocus
  php ~/bashtools/php_helpers/nginx/serverblock.php repo_name=$reponame sslcertificate=$sslcertificate APP_URL=$localurl

}

#sets nginx block for current repo focus by default or specify repo name and sslcertificate repofocus will be changed if set
function nginx-setserverblock() {

  reponame=$1
  if [ "$reponame" == "" ]; then #abort if no new reponame given
    exception "No repo create name specified, Aborting"
  fi
  sslcertificate=$2
  if [ "$sslcertificate" == "" ]; then
    sslcertificate="selfsigned"
  fi

  echo-newpage "NGINX Server block Set Up"
  echo "Using:"
  echo "$reponame.$serverid.com with certificate $sslcertificate"
  echo ""
  echo "You need to edit hosts file as described at"
  echo "https://www.howtogeek.com/784196/how-to-edit-the-hosts-file-on-windows-10-or-11/"
  echo "Add a line to your local hosts file (in directory C:\Windows\System32\drivers\etc): "
  localurl="$www_repofocus.$serverid.com"
  echo "$('net-wanIP')   $localurl"
  echo ""
  echo "and run this in windows CMD terminal where applicable (eg on dev laptop):"
  echo ""
  echo "ipconfig /flushdns"
  clear
  wait
  echo "Creating NGINX server block"
  echo-hr
  echo ""
  php ~/bashtools/php_helpers/nginx/serverblock.php repo_name=$reponame sslcertificate=$sslcertificate APP_URL=$localurl PHP_DD_VERSION=$PHP_DD_VERSION
  echo "setting file permissions for server block and restarting nginx"
  sudo chown $USER:www-data /etc/nginx/sites-enabled/$reponame
  nginx-restart
}

function nginx-testfunc() {
  noop=1
}

#help for this module
function nginx-h() {
  bash-helpformodule nginx
}

function nginx.h() {
  bash-helpformodule nginx
}

# Makes self signed cert so dev server can run  HTTPS- note this is an insecure certificate and will not be valid on live server
function nginx-cert-createselfsigned() {
  echo "Making self signed cert so dev server can run  HTTPS- note this is an insecure certificate and will not be valid on live server"
  # https://linuxize.com/post/redirect-http-to-https-in-nginx/
  #also see https://linuxize.com/post/redirect-http-to-https-in-nginx/
  #https://www.digitalocean.com/community/tutorials/how-to-create-a-self-signed-ssl-certificate-for-nginx-in-ubuntu-18-04
  echo "This requires a stable connection and can take a long time ~40 mins"
  echo "therefore its recommended to use a screen session for this in case of disconnect https://linuxize.com/post/how-to-use-linux-screen/?utm_content=cmp-true"
  echo-nl "when generating, can leave all blank"
  echo "This window will auto close when done, you may want to leave it running and open a new one"
  os_status=$((os_status + 1)) #we exit so need to update pointer here
  bash-writesettings
  echo-now
  sudo mkdir /etc/nginx
  sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 -keyout /etc/ssl/private/nginx-selfsigned.key -out /etc/ssl/certs/nginx-selfsigned.crt
  sudo openssl dhparam -out /etc/nginx/dhparam.pem 4096
  echo-now
  nginx-copyselfsignedcert
  exit
}

#copy preprepared ssl self signed certs for testing
function nginx-cert-copyselfsigned() {
  sudo cp ~/bashtools/templates/nginx/domainsetup/selfsslcert/nginx-selfsigned.crt /etc/ssl/certs/nginx-selfsigned.crt
  sudo cp ~/bashtools/templates/nginx/domainsetup/selfsslcert/nginx-selfsigned.key /etc/ssl/private/nginx-selfsigned.key
  sudo cp -R ~/bashtools/templates/nginx/domainsetup/selfsslcert/ssl-params.conf /etc/nginx/snippets/ssl-params.conf
  sudo cp ~/bashtools/templates/nginx/domainsetup/selfsslcert/dhparam.pem /etc/nginx/dhparam.pem
}

function nginx-sslcertSignedReissue() {
  tld=$1
  clear
  echo "This is to use a generate a real certification using a cert authority such as namecheap.com"
  echo-br
  echo-br "https://www.namecheap.com/support/knowledgebase/article.aspx/811/70/how-do-i-reissue-my-ssl-certificate/?utm_source=sendgrid_reissue&utm_medium=email&utm_campaign=mulsslreissued30"
  echo-br "Run this on your actual live server, not the test"
  echo-hr
  if [ "$tld" == "" ]; then
    read -p "Please enter the top domain name for the certificate eg 'example.co.uk' (subdomans are addressed later): " tld
  fi
  echo "Please work through these in order, note you may need to revisit after Authority has emailed you a certificate"
  options=("CSR Gen" "Upload CSR" "Domain Validation" "Certificate Upload")
  std-menulistarray options "Certifcate Generation Stage"
  stage=$MENUCHOICE
  clear
  echo-b $stage
  echo-hr
  if [ "$stage" == "CSR Gen" ]; then
    nginx-createCSR $tld
  elif [ "$stage" == "Upload CSR" ]; then
    echo "visit"
    echo "https://ap.www.namecheap.com/ProductList/SslCertificates"
    echo-br "And select REISSUE for the $tld domain"
    echo "Help page:"
    echo-br "https://www.namecheap.com/support/knowledgebase/article.aspx/811/70/how-do-i-reissue-my-ssl-certificate/?utm_source=sendgrid_reissue&utm_medium=email&utm_campaign=mulsslreissued30"
  elif [ "$stage" == "Domain Validation" ]; then
    echo "visit"
    echo-br "https://ap.www.namecheap.com/domains/ssl/reissue/34920515/liveinfo247.com/apps/DetailsPage/"
    echo-br "Use CNAME record as validation method"
    echo "Note:"
    echo-br "CNAME domain might be give something like (with any chose subdomains):"
    cnamedomain="_r1a1nd1om1k1e1y"
    cnamevalue="_r1a1n1d1o1m1v1a1l1u1e"
    echo "Domain: $cnamedomain.$tld  VALUE:  $cnamevalue"
    echo "Domain: $cnamedomain.subdomain1.$tld  VALUE:  $cnamevalue"
    echo-br "Domain: $cnamedomain.subdomain2.$tld  VALUE:  $cnamevalue"
    echo-br "Remove the TLD ($tld) in all Domains given so this becomes"
    echo "Domain: $cnamedomain  VALUE:  $cnamevalue"
    echo "Domain: $cnamedomain.subdomain1  VALUE:  $cnamevalue"
    echo-br "Domain: $cnamedomain.subdomain2  VALUE:  $cnamevalue"
    echo "Once the CNAME is validated wait for email containing certificate to run next stage"
  elif [ "$stage" == "Certificate Upload" ]; then
    echo "Help Page"
    echo-br "https://www.namecheap.com/support/knowledgebase/article.aspx/9419/33/installing-an-ssl-certificate-on-nginx/"
    echo "Download and extract the certificate file, and open the CRT file contained eg in Notepad and Copy Paste it"
    echo "Bundle Tool:"
    echo-br "https://decoder.link/result"
    echo-br "It will require copied CSR:"
    echo "Run decoder and scroll down to find 'Bundle (Nginx)'"
    echo "Click the floppy disk icon to download bundle"
  fi
}

#creates a new CSR file
function nginx-createCSR() {
  tld=$1
  if [ "$tld" == "" ]; then #abort if no new reponame given
    exception "Top level domain name required"
  fi
  #remove .com .co.uk etc for a plain name
  certname=${tld%.*}
  certname=${certname%.*}
  mkdir -p ~/sslfiles/$certname
  cd ~/sslfiles/$certname
  rm *.*
  echo-br "Now to generate CSR for $tld"
  echo "https://www.namecheap.com/support/knowledgebase/article.aspx/9446/2290/generating-csr-on-apache-opensslmodsslnginx-heroku/"
  echo-hr
  echo-br
  read -p "Country code [eg GB for Great Britain]: " CC
  read -p "State [eg Surrey]: " ST
  read -p "Locality [eg London]: " LO
  echo "Generating CSR - this may take a while"
  openssl req -nodes -newkey rsa:2048 -keyout $tld.key -out $tld.csr -subj "/C=$CC/ST=$ST/L=$LO/O=NA/OU=NA/CN=$tld"
  clear
  echo "Now go to your certificate supplier and enter this as the Certificate Signing Request"
  echo-nl
  echo-hr
  echo-br
  cat $tld.csr
  echo-br
  echo-hr
}

#guides obn creation and install registered cert - namecheap was used for certificate
function nginx-cert-createregistered() {
  echo "check this works after updates"
  return 0
  echo "Generating new CSR"
  echo "This may take an hour whereby this ssh window should be kept open, as we will need to request ssl key from third party"
  read -p "Enter main domain name the ssl cert will be againts eg example_com: " certdomain
  mkdir -p ~/sslfiles/$certdomain
  cd ~/sslfiles/$certdomain
  echo "Now to generate private keys to use for ssl cert"
  read -p "Country code [eg GB for Great Britain]: " CC
  read -p "State [eg Surrey]: " ST
  read -p "Locality [eg London]: " LO

  openssl req -nodes -newkey rsa:2048 -keyout $certdomain.key -out $certdomain.csr -subj "/C=$CC/ST=$ST/L=$LO/O=NA/OU=NA/CN=$certdomain"

  echo "Now go to your certificate supplier and enter this as the Certificate Signing Request"
  echo-nl
  echo-hr
  echo-br
  cat $certdomain.csr
  echo-br
  echo-hr
  read -p "Use CNAME validation and ensure this passes and hit enter when certificate is issued" wait

  cd ~/sslfiles/$certdomain

  read -p "FTP cert files or zip to ~/$USER/sslfiles/$certdomain and press ENTER when done"
  read -p "Is it a single zip file [y/n]: " input
  if [ "$input" == "y" ]; then
    mv *.zip $certdomain.zip #conform file names
    unzip $certdomain.zip
    rm $certdomain.zip
  fi
  mv *.crt $certdomain.crt #conform file names
  mv *.ca-bundle $certdomain.ca-bundle

  cat $certdomain.crt >"$certdomain"_chain.crt
  echo >>"$certdomain"_chain.crt#add a new line under cert, so can add .crt below
  cat $certdomain.ca-bundle >>"$certdomain"_chain.crt

  sudo mkdir -p /var/www/certs/$certdomain

  sudo cp "$certdomain"_chain.crt /var/www/certs/$certdomain/"$certdomain"_chain.crt
  sudo cp "$certdomain".key /var/www/certs/$certdomain/"$certdomain".key
  nginx-setserverblock $www_repofocus $certdomain
}

#edit current repo block
function nginx-wwwedit() {
  sudo nano /etc/nginx/sites-enabled/$www_repofocus
  nginx-restart
}
