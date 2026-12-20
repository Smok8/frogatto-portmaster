/* Ver android_bootstrap.hpp. Solo se compila en Android. */
#include "android_bootstrap.hpp"

#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

#include <unistd.h>

#include <SDL2/SDL.h>
#include <android/log.h>

namespace
{
	std::string g_game_dir_override;

	void log_info(const std::string& msg)
	{
		__android_log_print(ANDROID_LOG_INFO, "frogatto", "%s", msg.c_str());
		SDL_LogInfo(SDL_LOG_CATEGORY_APPLICATION, "%s", msg.c_str());
	}

	bool dir_exists(const std::string& path)
	{
		return !path.empty() && access(path.c_str(), F_OK) == 0;
	}

	bool looks_like_game_dir(const std::string& path)
	{
		/* El motor exige data/ + modules/ bajo el cwd. */
		return dir_exists(path + "/modules") && dir_exists(path + "/data");
	}

	std::string join(const char* base, const char* leaf)
	{
		if(base == nullptr || base[0] == '\0') {
			return std::string();
		}
		std::string result(base);
		if(result.back() != '/') {
			result += '/';
		}
		result += leaf;
		return result;
	}

	std::string find_game_dir()
	{
		if(!g_game_dir_override.empty()) {
			return g_game_dir_override;
		}
		if(const char* env = std::getenv("FROGATTO_GAME_DIR")) {
			if(env[0] != '\0') {
				return env;
			}
		}
		const char* external = SDL_AndroidGetExternalStoragePath();
		const char* internal = SDL_AndroidGetInternalStoragePath();
		const std::string candidates[] = {
			join(external, "game"),
			external ? std::string(external) : std::string(),
			join(internal, "game"),
			internal ? std::string(internal) : std::string(),
		};
		for(const std::string& candidate : candidates) {
			if(looks_like_game_dir(candidate)) {
				return candidate;
			}
		}
		/* Nada extraído todavía: chdir al sitio esperado igualmente,
		 * para que engine.log y .frogatto4/ caigan donde se busca al
		 * depurar, y que el error de módulo no encontrado sea claro. */
		log_info("AVISO: no se encontro el arbol del juego (data/ + modules/); "
			"se usa el primer candidato disponible");
		for(const std::string& candidate : candidates) {
			if(!candidate.empty()) {
				return candidate;
			}
		}
		return std::string();
	}

	bool has_arg(const std::vector<std::string>& argv, const char* name)
	{
		const std::string prefix = std::string(name) + "=";
		for(const std::string& arg : argv) {
			if(arg == name || arg.compare(0, prefix.size(), prefix) == 0) {
				return true;
			}
		}
		return false;
	}

	/* Split simple de FROGATTO_ARGS: espacios separan, comillas
	 * simples/dobles agrupan, sin escapes (suficiente para flags). */
	std::vector<std::string> split_args(const char* text)
	{
		std::vector<std::string> result;
		std::string current;
		char quote = '\0';
		for(const char* p = text; *p != '\0'; ++p) {
			if(quote != '\0') {
				if(*p == quote) {
					quote = '\0';
				} else {
					current += *p;
				}
			} else if(*p == '\'' || *p == '"') {
				quote = *p;
			} else if(*p == ' ' || *p == '\t') {
				if(!current.empty()) {
					result.push_back(current);
					current.clear();
				}
			} else {
				current += *p;
			}
		}
		if(!current.empty()) {
			result.push_back(current);
		}
		return result;
	}
}

extern "C" void frogatto_set_game_dir(const char* path)
{
	g_game_dir_override = path ? path : "";
}

void anura_android_bootstrap(std::vector<std::string>& argv)
{
	/* Botón atrás -> evento SDL en vez de cerrar la Activity. */
	SDL_SetHint(SDL_HINT_ANDROID_TRAP_BACK_BUTTON, "1");

	/* Sin teclado en pantalla: el juego se controla con mando/tactil
	 * y no pide texto. El hint va con prioridad override para que
	 * ningun SDL_StartTextInput() tardio lo reabra (fallo v0.5). */
	SDL_SetHintWithPriority(SDL_HINT_ENABLE_SCREEN_KEYBOARD, "0",
		SDL_HINT_OVERRIDE);
	SDL_StopTextInput();

	const std::string game_dir = find_game_dir();
	if(!game_dir.empty()) {
		if(chdir(game_dir.c_str()) == 0) {
			log_info("cwd del juego: " + game_dir);
		} else {
			log_info("ERROR: no se pudo hacer chdir a " + game_dir);
		}
	} else {
		log_info("ERROR: sin directorio del juego; cwd queda en / y el modulo no cargara");
	}

	/* Idioma: el motor lee LANG/LC_ALL (i18n::use_system_locale),
	 * que en Android no existen. Defecto español, sin pisar lo que
	 * ponga Java. */
	if(const char* lang = std::getenv("FROGATTO_LANG")) {
		if(lang[0] != '\0') {
			setenv("LANG", lang, 1);
		}
	} else if(std::getenv("LANG") == nullptr && std::getenv("LC_ALL") == nullptr) {
		setenv("LANG", "es_ES.UTF-8", 1);
	}

	/* Defaults seguros para móvil. Van delante: los argumentos de
	 * Java (getArguments) y los del módulo se parsean después y
	 * ganan. Cada uno se omite si ya viene él o su contrario. */
	struct DefaultArg { const char* arg; const char* contrary; };
	static const DefaultArg defaults[] = {
		/* Sin data/compiled/gui.cfg en el paquete, load_compiled
		 * (defecto histórico Android) aborta el arranque. */
		{ "--no-compiled", "--compiled" },
		/* 16bpp degrada y el chequeo de memoria que lo revertiría
		 * no hace nada en Android. */
		{ "--textures32", "--textures16" },
		/* Pausa al perder foco / pasar a segundo plano. */
		{ "--autopause", "--no-autopause" },
		{ "--fullscreen", "--windowed" },
		{ "--no-tests", "--tests" },
	};
	std::vector<std::string> merged;
	for(const DefaultArg& def : defaults) {
		if(!has_arg(argv, def.arg) && !has_arg(argv, def.contrary)) {
			merged.emplace_back(def.arg);
		}
	}
	merged.insert(merged.end(), argv.begin(), argv.end());

	if(const char* env_args = std::getenv("FROGATTO_ARGS")) {
		std::vector<std::string> extra = split_args(env_args);
		merged.insert(merged.end(), extra.begin(), extra.end());
	}

	argv.swap(merged);

	std::string summary = "argumentos:";
	for(const std::string& arg : argv) {
		summary += " " + arg;
	}
	log_info(summary);
}
