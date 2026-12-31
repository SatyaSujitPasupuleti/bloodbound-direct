// Queue curl handles but never run the network pump.
#include <assert.h>
#include <stdint.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include "../src/network.h"
int main(void) {
    // Inspect the anonymous catalog handle without starting a network request.
    const char *catalog="https://raw.githubusercontent.com/org/books/HEAD/catalog.json";
    assert(begin_job(&repo_job,catalog));
    char *effective=NULL;
    assert(curl_easy_getinfo(repo_job.handle,CURLINFO_EFFECTIVE_URL,&effective)==CURLE_OK);
    assert(effective && !strcmp(effective,catalog));
    assert(collect("{}",1,2,&repo_job)==2);
    assert(collect("x",1,512000,&repo_job)==0 && repo_job.length==2);
    stop_job(&repo_job);
    assert(!repo_job.handle && !repo_job.data && !repo_job.length);
    const char *valid="https://covers.openlibrary.org/b/id/42-M.jpg?default=false";
    const char *invalid="https://covers.openlibrary.org.evil.test/b/id/42-M.jpg";
    assert(!start_cover(&jacket,(const uint8_t*)invalid,strlen(invalid)));
    assert(start_cover(&jacket,(const uint8_t*)valid,strlen(valid)));
    assert(cover_lane(12)==&jacket && cover_lane(11)==&priority_jacket);
    assert(jacket.handle && !priority_jacket.handle);
    stop_job(&jacket);
    curl_multi_cleanup(multi);
    puts("Anonymous catalog and independent HTTPS cover handles verified");
}
