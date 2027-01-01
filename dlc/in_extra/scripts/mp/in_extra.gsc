// DLC: Cod MW2 In Extra Content
// En partida (solo el host): tecla 5 = abrir y bajar por el menu, F = elegir.
#include maps\mp\_utility;
#include common_scripts\utility;
#include maps\mp\gametypes\_hud_util;

init()
{
	if ( getDvarInt( "so_modo" ) )
		return; // Spec Ops va sin extras
	foreach ( arma in armasJuego() )
		precacheItem( arma );
	precacheItem( "cheytac_mp" );
	precacheItem( "usp_mp" );
	level.in_fx = loadfx( "explosions/grenadeExp_dirt" );
	setDvarIfUninitialized( "in_modo", 0 );      // 0 normal, 1 oleadas, 2 juego de armas, 3 una bala, 4 francos, 5 cuchillos
	setDvarIfUninitialized( "in_velocidad", 0 );
	setDvarIfUninitialized( "in_vampiro", 0 );
	setDvarIfUninitialized( "in_explosivas", 0 );
	level.in_oleada = 0;
	level thread conexiones();
	level thread oleadas();
	level thread engancharDano();
}

armasJuego()
{
	return strtok( "usp_mp deserteagle_mp spas12_mp model1887_mp mp5k_mp p90_mp ump45_mp m4_mp ak47_mp famas_mp rpd_mp barrett_mp rpg_mp", " " );
}

tx( es, en )
{
	if ( getDvarInt( "ev_ingles" ) )
		return en;
	return es;
}

esBot( p )
{
	return isDefined( p.pers["isBot"] ) && p.pers["isBot"];
}

conexiones()
{
	level endon( "game_ended" );
	for ( ;; )
	{
		level waittill( "connected", p );
		p thread jugador();
		p thread balasExplosivas();
		if ( p isHost() )
			p thread menuExtra();
	}
}

// en "una bala" cada disparo de la pistola mata
engancharDano()
{
	level endon( "game_ended" );
	gameFlagWait( "prematch_done" );
	level.in_danoOriginal = level.callbackPlayerDamage;
	level.callbackPlayerDamage = ::danoExtra;
}

danoExtra( eInflictor, eAttacker, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, psOffsetTime )
{
	if ( getDvarInt( "in_modo" ) == 3 && isDefined( sWeapon ) && sWeapon == "usp_mp" )
		iDamage = 1000;
	self [[level.in_danoOriginal]]( eInflictor, eAttacker, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, psOffsetTime );
}

jugador()
{
	level endon( "game_ended" );
	self endon( "disconnect" );
	gameFlagWait( "prematch_done" );

	bajas = self.kills;
	muertes = self.deaths;
	self.in_arma = 0;
	modoAntes = 0;
	vivo = false;
	vidaExtra = 0;
	rapido = false;

	for ( ;; )
	{
		wait 0.2;
		modo = getDvarInt( "in_modo" );
		if ( modo != modoAntes )
		{
			modoAntes = modo;
			self.in_arma = 0;
			vivo = false; // obliga a dar las armas del modo nuevo
		}

		nuevas = self.kills - bajas;
		bajas = self.kills;
		if ( self.deaths != muertes )
		{
			muertes = self.deaths;
			vidaExtra = 0;
			vivo = false;
		}
		if ( !isAlive( self ) || isDefined( self.lastStand ) || isDefined( self.ev_piloto ) )
			continue;

		recien = !vivo;
		vivo = true;
		if ( recien )
			wait 0.3; // despues de que el juego entregue la clase

		if ( getDvarInt( "in_velocidad" ) )
		{
			self setMoveSpeedScale( 1.4 );
			rapido = true;
		}
		else if ( rapido )
		{
			self setMoveSpeedScale( 1 );
			rapido = false;
		}

		if ( getDvarInt( "in_vampiro" ) && nuevas > 0 )
		{
			vidaExtra += 25 * nuevas;
			if ( vidaExtra > 150 )
				vidaExtra = 150;
			self.health = self.maxhealth + vidaExtra;
			if ( !esBot( self ) )
				self iPrintLn( tx( "^1Vampiro: vida recuperada", "^1Vampire: health restored" ) );
		}

		if ( modo == 2 && nuevas > 0 )
		{
			self.in_arma += nuevas;
			lista = armasJuego();
			if ( self.in_arma >= lista.size )
			{
				ganar( self );
				return;
			}
			self darSolo( lista[self.in_arma], -1 );
			if ( !esBot( self ) )
				self iPrintLnBold( tx( "Arma ", "Weapon " ) + ( self.in_arma + 1 ) + " / " + lista.size );
		}

		if ( modo < 2 )
			continue;

		self.killStreaks = []; // en los modos de armas no hay rachas
		arma = "usp_mp";
		if ( modo == 2 )
		{
			lista = armasJuego();
			arma = lista[self.in_arma];
		}
		if ( modo == 4 )
			arma = "cheytac_mp";

		if ( recien || !self hasWeapon( arma ) )
		{
			balas = -1; // llena
			if ( modo == 3 )
				balas = 1;
			if ( modo == 5 )
				balas = 0;
			self darSolo( arma, balas );
		}
		else if ( modo == 3 && nuevas > 0 )
			self setWeaponAmmoClip( arma, self getWeaponAmmoClip( arma ) + nuevas );
		else if ( modo == 2 || modo == 4 )
			self giveMaxAmmo( arma );

		if ( self getCurrentWeapon() != arma && self getCurrentWeapon() != "none" )
			self switchToWeapon( arma );
	}
}

// balas: -1 = llena, otro numero = solo esas
darSolo( arma, balas )
{
	self takeAllWeapons();
	self giveWeapon( arma );
	if ( balas >= 0 )
	{
		self setWeaponAmmoClip( arma, balas );
		self setWeaponAmmoStock( arma, 0 );
	}
	else
		self giveMaxAmmo( arma );
	self switchToWeapon( arma );
}

ganar( quien )
{
	iPrintLnBold( quien.name + tx( " completo el Juego de Armas!", " finished Gun Game!" ) );
	ganador = quien;
	if ( level.teamBased )
		ganador = quien.team;
	level thread maps\mp\gametypes\_gamelogic::endGame( ganador, "Gun Game" );
}

balasExplosivas()
{
	level endon( "game_ended" );
	self endon( "disconnect" );
	for ( ;; )
	{
		self waittill( "weapon_fired" );
		if ( !getDvarInt( "in_explosivas" ) )
			continue;
		ojo = self getEye();
		fin = ojo + anglesToForward( self getPlayerAngles() ) * 8000;
		golpe = bulletTrace( ojo, fin, true, self );
		playFx( level.in_fx, golpe["position"] );
		radiusDamage( golpe["position"], 130, 70, 20, self );
		wait 0.15;
	}
}

// OLEADAS: tu equipo contra bots cada vez mas duros. Vidas compartidas. 10 oleadas.
oleadas()
{
	level endon( "game_ended" );
	gameFlagWait( "prematch_done" );
	for ( ;; )
	{
		wait 1;
		if ( getDvarInt( "in_modo" ) != 1 )
			continue;
		jugarOleadas();
	}
}

jugarOleadas()
{
	host = undefined;
	foreach ( p in level.players )
	{
		if ( p isHost() )
			host = p;
	}
	if ( !isDefined( host ) )
		return;

	vidas = 5;
	marcador = createServerFontString( "objective", 1.4 );
	marcador setPoint( "TOP", "TOP", 0, 8 );

	muertes = [];
	foreach ( p in level.players )
		muertes[p getEntityNumber() + ""] = p.deaths;

	for ( n = 1; n <= 10; n++ )
	{
		level.in_oleada = n;
		iPrintLnBold( tx( "^3OLEADA ", "^3WAVE " ) + n );
		wait 3;
		faltan = 5 + 3 * n;
		vidaBot = 100 + 25 * ( n - 1 );

		antes = [];
		foreach ( p in level.players )
			antes[p getEntityNumber() + ""] = p.kills;

		while ( faltan > 0 )
		{
			if ( getDvarInt( "in_modo" ) != 1 )
			{
				marcador destroy();
				return;
			}
			foreach ( p in level.players )
			{
				llave = p getEntityNumber() + "";
				if ( !isDefined( antes[llave] ) )
					antes[llave] = p.kills;
				if ( !isDefined( muertes[llave] ) )
					muertes[llave] = p.deaths;

				if ( esBot( p ) )
				{
					// solo los bots enemigos se hacen mas duros
					if ( level.teamBased && p.team == host.team )
						continue;
					if ( !isAlive( p ) )
						p.in_duro = undefined;
					else if ( !isDefined( p.in_duro ) || p.in_duro != n )
					{
						p.in_duro = n;
						p.maxhealth = vidaBot;
						p.health = vidaBot;
					}
					continue;
				}
				faltan -= p.kills - antes[llave];
				antes[llave] = p.kills;
				vidas -= p.deaths - muertes[llave];
				muertes[llave] = p.deaths;
			}
			if ( faltan < 0 )
				faltan = 0;
			marcador setText( tx( "Oleada ", "Wave " ) + n + tx( "   Faltan: ", "   Left: " ) + faltan + tx( "   Vidas: ", "   Lives: " ) + vidas );

			if ( vidas <= 0 )
			{
				iPrintLnBold( tx( "^1Se acabaron las vidas en la oleada ", "^1Out of lives on wave " ) + n );
				perdedor = host;
				foreach ( p in level.players )
				{
					if ( esBot( p ) )
						perdedor = p;
				}
				if ( level.teamBased )
					perdedor = getOtherTeam( host.team );
				level thread maps\mp\gametypes\_gamelogic::endGame( perdedor, "Oleadas" );
				return;
			}
			wait 0.25;
		}

		vidas++;
		iPrintLnBold( tx( "^2Oleada superada! +1 vida", "^2Wave cleared! +1 life" ) );
		foreach ( p in level.players )
		{
			if ( !esBot( p ) && isAlive( p ) )
				p giveMaxAmmo( p getCurrentWeapon() );
		}
		wait 5;
	}

	ganador = host;
	if ( level.teamBased )
		ganador = host.team;
	level thread maps\mp\gametypes\_gamelogic::endGame( ganador, tx( "Sobreviviste a las 10 oleadas", "You survived all 10 waves" ) );
}

opciones()
{
	lista = [];
	lista[0] = tx( "Normal", "Normal" );
	lista[1] = tx( "Oleadas", "Waves" );
	lista[2] = tx( "Juego de armas", "Gun game" );
	lista[3] = tx( "Una en la recamara", "One in the chamber" );
	lista[4] = tx( "Solo francotiradores", "Snipers only" );
	lista[5] = tx( "Solo cuchillos", "Knives only" );
	lista[6] = tx( "Super velocidad: ", "Super speed: " ) + encendido( "in_velocidad" );
	lista[7] = tx( "Vampiro: ", "Vampire: " ) + encendido( "in_vampiro" );
	lista[8] = tx( "Balas explosivas: ", "Explosive bullets: " ) + encendido( "in_explosivas" );
	lista[9] = tx( "Cerrar", "Close" );
	return lista;
}

encendido( dvar )
{
	if ( getDvarInt( dvar ) )
		return "^2ON^7";
	return "^1OFF^7";
}

menuExtra()
{
	level endon( "game_ended" );
	self endon( "disconnect" );
	gameFlagWait( "prematch_done" );
	self notifyOnPlayerCommand( "in_bajar", "+actionslot 1" );
	self notifyOnPlayerCommand( "in_elegir", "+activate" );
	self notifyOnPlayerCommand( "in_elegir", "+usereload" );
	self iPrintLn( tx( "^3In Extra Content: pulsa [{+actionslot 1}]", "^3In Extra Content: press [{+actionslot 1}]" ) );

	for ( ;; )
	{
		self waittill( "in_bajar" );
		self dibujarMenu();
	}
}

dibujarMenu()
{
	titulo = self createFontString( "objective", 1.6 );
	titulo setPoint( "CENTER", "CENTER", 0, -110 );
	titulo setText( "^3IN EXTRA CONTENT" );
	lineas = [];
	for ( i = 0; i < 10; i++ )
	{
		lineas[i] = self createFontString( "default", 1.4 );
		lineas[i] setPoint( "CENTER", "CENTER", 0, -85 + i * 17 );
	}

	elegido = 0;
	for ( ;; )
	{
		textos = opciones();
		for ( i = 0; i < 10; i++ )
		{
			if ( i == elegido )
				lineas[i] setText( "^3> " + textos[i] + " <" );
			else
				lineas[i] setText( textos[i] );
		}

		tecla = self waittill_any_timeout( 8, "in_bajar", "in_elegir" );
		if ( tecla == "in_bajar" )
		{
			elegido = ( elegido + 1 ) % 10;
			continue;
		}
		if ( tecla != "in_elegir" || elegido == 9 )
			break;

		if ( elegido < 6 )
		{
			setDvar( "in_modo", elegido );
			iPrintLnBold( tx( "^3Modo: ", "^3Mode: " ) + textos[elegido] );
			break;
		}
		dvar = "in_velocidad";
		if ( elegido == 7 )
			dvar = "in_vampiro";
		if ( elegido == 8 )
			dvar = "in_explosivas";
		setDvar( dvar, !getDvarInt( dvar ) );
	}

	titulo destroy();
	foreach ( linea in lineas )
		linea destroy();
}
