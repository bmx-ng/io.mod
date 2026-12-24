// Build with clang++ -std=c++11 -Iefsw/include tests/shutdown_macos.cpp
// fswatcher.release.macos.arm64.a -framework CoreServices -framework CoreFoundation
// Run with a fresh directory path. Test efsw directly, without the BlitzMax poller.
#include <efsw/efsw.h>
#include <atomic>
#include <cstdio>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

enum Mode { ExternalClose, RemoveSelf, CloseSelf };
struct State {
	Mode mode;
	std::atomic<int> calls{0};
	std::atomic<bool> finished{false};
};

static void onChange(efsw_watcher watcher, efsw_watchid id, const char*, const char*,
					 enum efsw_action, const char*, void* param) {
	State& state = *static_cast<State*>(param);
	if (++state.calls != 1) return;
	if (state.mode == ExternalClose)
		usleep(100000); // The caller must wait for this callback to return.
	else if (state.mode == RemoveSelf)
		efsw_removewatch_byid(watcher, id);
	else
		efsw_release(watcher);
	state.finished = true;
}

int main(int argc, char** argv) {
	alarm(30);
	if (argc != 2 || mkdir(argv[1], 0700) || chdir(argv[1])) return 1;
	char folder[4096];
	if (!getcwd(folder, sizeof(folder))) return 2;
	for (int mode = ExternalClose; mode <= CloseSelf; ++mode) {
		State state;
		state.mode = static_cast<Mode>(mode);
		auto watcher = efsw_create(0);
		if (efsw_addwatch(watcher, folder, onChange, 1, &state) < 0) return 3;
		efsw_watch(watcher);
		for (int i = 0; i < 100; ++i) {
			char name[32];
			snprintf(name, sizeof(name), "%d.txt", i);
			int fd = open(name, O_CREAT | O_EXCL | O_WRONLY, 0600);
			if (fd < 0 || close(fd) || unlink(name)) return 4;
		}
		for (int i = 0; i < 5000 && !state.calls; ++i) usleep(1000);
		if (!state.calls) return 5;
		if (mode == ExternalClose) {
			efsw_release(watcher);
			if (!state.finished) return 6;
		} else {
			while (!state.finished) usleep(1000);
			if (mode == RemoveSelf) efsw_release(watcher);
			usleep(50000);
			if (state.calls != 1) return 7;
		}
	}
	if (chdir("..") || rmdir(folder)) return 8;
	puts("Native shutdown passed");
}
