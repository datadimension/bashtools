#!/usr/bin/env bash

function mysql-install() {
  #https://support.rackspace.com/how-to/installing-mysql-server-on-ubuntu/
  #ignore part about ufw, we will do that seperate
  echo "Follow this guide for mysql 8"
  echo "https://tastethelinux.com/upgrade-mysql-server-from-5-7-to-8-ubuntu-18-04/"
  echo "Do you want MySQL here - if this a a dev server you might want to use production or database server"
  read -p "Y/n" confirm
  if [ "$confirm" != "Y" ]; then
    return 0
  fi
  sudo apt-get -y install mysql-server

  #set max security and remove min priviledges such as root access
  sudo mysql_secure_installation utility
  sudo systemctl start mysql
  sudo systemctl enable mysql

  #set bind address for all ip addresses so can remote access
  # bind-address            = 0.0.0.0
  echo "
We need to edit /etc/mysql/mysql.conf.d/mysqld.cnf
set bind address for all ip addresses so can remote access
bind-address            = 0.0.0.0 #remove 127.0.0.1
bind-address            = <wan ip address>
Enter to edit conf ....
"
  wait
  sudo nano +31 /etc/mysql/mysql.conf.d/mysqld.cnf
  sudo systemctl restart mysql
  sudo ufw allow mysql
  echo "Now to CREATE sql script to add new user"
  echo "NOTE YOU WILL HAVE TO RUN IT TO ADD THE USER"
  echo "Enter new SQL admin username"
  read sqluser
  echo "Enter new SQL admin password"
  read -s pword
  echo ""
  echo "log in to mysql using sudo mysql and run:"
  echo "CREATE USER '"$sqluser"'@'%' IDENTIFIED BY '"$pword"';"
  echo "GRANT ALL PRIVILEGES ON *.* TO '"$sqluser"'@'%' WITH GRANT OPTION;"
  echo "FLUSH PRIVILEGES;"
  echo "select host, user from mysql.user;"
  echo ""
  echo "
Note if something breaks or password is lost:
sudo mysql --no-defaults --force --user=root --host=localhost --database=mysql
add user
"
}

function mysql-getversion() {
  if [ -f /etc/init.d/mysql* ]; then
    __RESULT=$(mysql -V)
  else
    __RESULT="not installed"
  fi
}

function mysql-login() {
  mysql-getversion
  if [ "$__RESULT" == "not installed" ]; then #abort if no new reponame given
    exception "cannot log in, MYSQL not installed"
  fi
  echo ""
  echo ""
  echo "opening MYSQL [exit to return] ---->"
  sudo mysql
}

function mysql-projectsetupguide() {
  echo "ssh to PRODUCTION database server and run as directed"
  echo-b "mysql-projectcreate $db_app"
  wait "Finished database ? Enter to continue"
}

function mysql-projectcreate() {
  app_schema=$1
  mysql-createrepodatabase $app_schema
  mysql-setrepoaccess_credentials $app_schema
  mysql-create_tabledefaults $app_schema
  mysql-create_viewdefaults $app_schema
  mysql-create_triggerdefaults $app_schema
}

function mysql-createrepodatabase() {
  app_schema=$1
  if [ "$app_schema" == "" ]; then
    exception "You need to specify a repo name to create a database for it"
  fi
  mysql-scriptgen_messageheader
  echo "create database $app_schema;"
  echo "use $app_schema;"
  echo-hr
  mysql-login
}

#generates user and permissions php and mysql admin log on for current bash user, reseting all permissions for previous user
function mysql-setrepoaccess_credentials() {
  clear
  app_schema=$1
  if [ "$app_schema" == "" ]; then
    exception "You need to specify a repo name to create users for it"
  fi
  read -p "Confirm you want to set / reset mysql priviledges for $app_schema [y/n]" app_schema_permission_reset
  if [ "$app_schema_permission_reset" != "y" ]; then
    exception "cancelled reset mysql permissions"
  fi
  newmysqlpassword="PWD_$(uuidgen)_"
  clear
  mysql-scriptgen_messageheader "For reseting admin and php credentials"
  echo "DROP USER IF EXISTS '"$app_schema"_admin';"
  echo "DROP USER IF EXISTS '"$app_schema"_php';"
  echo ""
  echo "CREATE USER '"$app_schema"_admin'@'%' IDENTIFIED BY '$newmysqlpassword';"
  echo "CREATE USER '"$app_schema"_php'@'%' IDENTIFIED BY '$newmysqlpassword';"
  echo ""
  echo "GRANT SELECT,EXECUTE, SHOW VIEW ON ddDB.* TO '"$app_schema"_admin'@'%';"
  echo-nl "GRANT ALL PRIVILEGES ON $app_schema.* TO '"$app_schema"_admin'@'%' WITH GRANT OPTION;"
  echo "GRANT SELECT,EXECUTE on ddDB.* TO '"$app_schema"_php'@'%';"
  echo-nl "GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE on $app_schema.* TO '"$app_schema"_php'@'%';"
  echo "FLUSH PRIVILEGES;"
  echo ""
  mysql-login
  echo-hr
  echo "Password to note:"
  echo $newmysqlpassword
}

function mysql-create_tabledefaults() {
  app_schema=$1
  if [ "$app_schema" == "" ]; then
    exception "You need to specify a repo name to create tables for it"
  fi

  mysql-scriptgen_messageheader "for creating tables under database '$app_schema'"
  echo-hr
  declare -a sqltables=(
    "_account"
    "_apisettings"
    "_appsettings"
    "_appConfig"
    "_appUserConfig"#defines config variables for each user
    "_appUserConfig_default" #defines defaults to reset to
    "_cron"
    "_dbTableMap"
    "_dbquery"
    "_ddapiauth"
    "_emailq"
    "_iCalendar_event"
    "_iCalendar_eventadditional"
    "_iCalendar_usereventadditional"
    "_iconsource"
    "_libmedia"
    "_listplanner"
    "_location"
    "_geolocation"
    "_monitor"
    "_notification"
    "_permissions"
    "_person"
    "_servernet"
    "_sessions"
    "_siteplanner"
    "_sysquery"
    "_widgetgroups"
    "_widgets"
    "users"
  )

  size=${#sqltables[@]}
  i=0
  echo "use $app_schema;"
  while [ $i -lt $size ]; do
    tablename="${sqltables[$i]}"
    echo "create table if not exists $tablename like ddDB.$tablename;"
    i=$(($i + 1))
  done
  echo ""
  echo "set domain UUID"
  echo "insert into _appconfig(cfg_class,cfg_name,value,$(UUID),info) values('domain','UUID',UUID(),UUID(),'unique id of this domain')"
  mysql-login
}

function mysql-create_triggerdefaults() {
  clear
  app_schema=$1
  if [ "$app_schema" == "" ]; then
    exception "You need to specify a repo name to create triggers for it"
  fi
  echo ""
  echo "MYSQL script generator"
  echo "for triggers:"
  echo "Must be run in terminal"
  echo "see known issues at https://docs.google.com/document/d/1bMTcUt6DQW70PZvOneYKQEtTy_3UYQZ2VWJ8JlJAldE/edit?tab=t.nuyadt813088#heading=h.f2siiedaie44"
  echo "you will need to copy and run SQL script"
  echo ""
  echo-hr
  declare -a sqltables=(
    "_appConfig"
    "_appUserConfig"
    "_widgets"
  )
  size=${#sqltables[@]}
  i=0
  echo "use $app_schema;"
  while [ $i -lt $size ]; do
    tablename="${sqltables[$i]}"
    echo "drop trigger if exists $app_schema."$tablename"_BEFORE_INSERT;"
    echo "delimiter //"
    echo "CREATE DEFINER = CURRENT_USER TRIGGER $app_schema."$tablename"_BEFORE_INSERT BEFORE INSERT ON $app_schema.$tablename FOR EACH ROW"
    echo "BEGIN"
    echo "IF new.UUID IS NULL THEN"
    echo "SET new.UUID = uuid();"
    echo "END IF;"
    echo "END;//"
    echo "delimiter ;"
    i=$(($i + 1))
  done
  mysql-login
}

function mysql-create_viewdefaults() {
  app_schema=$1
  if [ "$app_schema" == "" ]; then
    exception "You need to specify a repo name to create views for it"
  fi
  declare -a sqlviewnames=(
    "_domainwidgets"
    "_domainmedia"
  )
  declare -a sqlviewtables=(
    "_widgets"
    "_libmedia"
  )
  size=${#sqlviewnames[@]}
  i=0
  echo "use $app_schema;"
  while [ $i -lt $size ]; do
    mysql-scriptgen_messageheader "$((i + 1)) of $size - Table view '$viewname' under database '$app_schema'"
    viewname="${sqlviewnames[$i]}"
    viewtable="${sqlviewtables[$i]}"
    echo "CREATE ALGORITHM = UNDEFINED DEFINER = '$app_schema_admin'@'%' SQL SECURITY INVOKER VIEW $app_schema.$viewname AS select * from ddDB.$viewtable union all select * from $app_schema.$viewtable;"
    i=$(($i + 1))
    echo-hr
    mysql-login
  done
}

function mysql-scriptgen_messageheader() {
  msg=$1
  clear
  echo "MYSQL script generator"
  echo "for triggers:"
  echo "Please also see known issues at "
  echo "https://docs.google.com/document/d/1bMTcUt6DQW70PZvOneYKQEtTy_3UYQZ2VWJ8JlJAldE/edit?tab=t.nuyadt813088#heading=h.f2siiedaie44"
  echo "you will need to copy and run SQL script"
  echo ""
  echo -e "${weight_bold}${color_red}ON THE DATABASE PRODUCTION SERVER${font_reset}"
  echo ""
  echo "and then type exit at each stage"
  echo-hr
  echo "MySQL script $msg:"
  echo-hr
}
