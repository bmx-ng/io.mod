#include <brl.mod/blitz.mod/blitz.h>
#include <dlfcn.h>
#include <pthread.h>
#include <sys/stat.h>
#include <dirent.h>
#include <fcntl.h>
#include <unistd.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// GIO returns no receipt. Identify the moved inode, never guess from a name.
static int locate(const char *base, const struct stat *old, BBString **destination) {
    char folder[PATH_MAX], path[PATH_MAX];
    if (snprintf(folder,sizeof(folder),"%s/files",base)>=(int)sizeof(folder)) return 0;
    DIR *dir=opendir(folder);
    if (!dir) return 0;
    struct dirent *entry;
    int found=0;
    while ((entry=readdir(dir))) {
        if (!strcmp(entry->d_name,".") || !strcmp(entry->d_name,"..")) continue;
        struct stat st;
        if (fstatat(dirfd(dir),entry->d_name,&st,AT_SYMLINK_NOFOLLOW) ||
            st.st_dev!=old->st_dev || st.st_ino!=old->st_ino) continue;
        if (found || snprintf(path,sizeof(path),"%s/%s",folder,entry->d_name)>=(int)sizeof(path)) {
            found=0;
            break;
        }
        found=1;
    }
    closedir(dir);
    if (found) *destination=bbStringFromUTF8String((const unsigned char *)path);
    return found;
}

static void receipt(const char *path,const struct stat *old,BBString **destination) {
    char base[PATH_MAX], parent[PATH_MAX];
    const char *data=getenv("XDG_DATA_HOME"), *home=getenv("HOME");
    int n=-1;
    if (data && *data=='/') n=snprintf(base,sizeof(base),"%s/Trash",data);
    else if (home && *home=='/') n=snprintf(base,sizeof(base),"%s/.local/share/Trash",home);
    struct stat st;
    if (n>=0 && n<(int)sizeof(base) && !stat(base,&st) && st.st_dev==old->st_dev &&
        locate(base,old,destination)) return;
    if (strlen(path)>=sizeof(parent)) return;
    parent[0]=0;
    char *slash;
    // Resolve the mount by walking up from the item's original directory.
    char root[PATH_MAX];
    strcpy(root,path);
    while ((slash=strrchr(root,'/'))) {
        *slash=0;
        if (!*root || stat(root,&st) || st.st_dev!=old->st_dev) break;
        strcpy(parent,root);
    }
    const char *mount=parent;
    n=snprintf(base,sizeof(base),"%s/.Trash/%u",mount,(unsigned)getuid());
    if (n>=0 && n<(int)sizeof(base) && locate(base,old,destination)) return;
    n=snprintf(base,sizeof(base),"%s/.Trash-%u",mount,(unsigned)getuid());
    if (n>=0 && n<(int)sizeof(base)) locate(base,old,destination);
}

// Optional desktop library. Keep GIO loaded once its types have been registered.
typedef struct { unsigned int domain; int code; char *message; } TrashError;
static pthread_once_t once = PTHREAD_ONCE_INIT;
static void *(*file_for_path)(const char *);
static int (*file_trash)(void *,void *,TrashError **);
static void (*release_file)(void *);
static void (*release_error)(TrashError *);

static void load_gio(void) {
    void *gio = dlopen("libgio-2.0.so.0", RTLD_NOW | RTLD_LOCAL);
    if (!gio) return;
    file_for_path = dlsym(gio,"g_file_new_for_path");
    file_trash = dlsym(gio,"g_file_trash");
    release_file = dlsym(gio,"g_object_unref");
    release_error = dlsym(gio,"g_error_free");
}

int io_trash_linux(const char *path, BBString **problem, BBString **destination) {
    pthread_once(&once,load_gio);
    if (!file_for_path || !file_trash || !release_file || !release_error) return 0;
    void *file = file_for_path(path);
    if (!file) return 0;
    TrashError *error = NULL;
    struct stat old;
    int known=!lstat(path,&old);
    int ok = file_trash(file,NULL,&error);
    if (ok && known) receipt(path,&old,destination);
    if (error) {
        *problem = bbStringFromUTF8String((const unsigned char *)error->message);
        release_error(error);
    }
    release_file(file);
    return ok;
}
