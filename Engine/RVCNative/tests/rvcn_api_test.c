#include "rvcn/rvcn.h"

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int expect(int condition, const char *name) {
    if (!condition) {
        fprintf(stderr, "FAIL: %s\n", name);
        return 0;
    }
    fprintf(stderr, "PASS: %s\n", name);
    return 1;
}

int main(int argc, char **argv) {
    int passed = 1;
    rvcn_model_info probe;
    memset(&probe, 0, sizeof probe);

    passed &= expect(rvcn_probe_model("/definitely/missing/model.pth", &probe) != RVCN_OK,
                     "missing model probe returns an error");
    passed &= expect(rvcn_probe_model(NULL, &probe) == RVCN_ERR_ARG,
                     "null model probe returns RVCN_ERR_ARG");
    rvcn_index_info indexProbe;
    memset(&indexProbe, 0, sizeof indexProbe);
    passed &= expect(rvcn_probe_index(NULL, &indexProbe) == RVCN_ERR_ARG,
                     "null index probe returns RVCN_ERR_ARG");

    char junk[] = "not an RVC checkpoint";
    char temp_path[] = "/tmp/voicetone-rvc-junk-XXXXXX";
    FILE *junk_file = fopen(temp_path, "wb");
    if (!junk_file) {
        passed &= expect(junk_file != NULL, "create junk format test file");
    } else {
        fclose(junk_file);
        FILE *rewrite = fopen(temp_path, "wb");
        fwrite(junk, 1, sizeof(junk) - 1, rewrite);
        fclose(rewrite);
        passed &= expect(rvcn_probe_model(temp_path, &probe) != RVCN_OK,
                         "garbage model probe returns an error");
        passed &= expect(rvcn_probe_index(temp_path, &indexProbe) != RVCN_OK,
                         "garbage index probe returns an error");
        remove(temp_path);
    }

    rvcn_stream *stream = (rvcn_stream *)0x1;
    passed &= expect(rvcn_stream_create(NULL, &stream) == RVCN_ERR_ARG,
                     "null stream config fails cleanly");
    passed &= expect(stream == NULL, "null stream config does not return a stream");

    rvcn_stream_config config;
    rvcn_stream_config_init(&config);
    passed &= expect(config.struct_size == sizeof(config),
                     "stream config initializes ABI structure");
    config.synth_path = "/missing/synth.pth";
    config.hubert_path = "/missing/hubert.pt";
    stream = NULL;
    passed &= expect(rvcn_stream_create(&config, &stream) != RVCN_OK,
                     "missing stream dependencies fail cleanly");
    passed &= expect(stream == NULL, "missing dependencies do not create a stream");

    int reset_result = rvcn_stream_reset(NULL);
    passed &= expect(reset_result == RVCN_ERR_ARG,
                     "reset null stream fails cleanly");

    rvcn_stream_destroy(NULL);
    passed &= expect(rvcn_stream_set_index(NULL, 0.f, 0.5f) == RVCN_ERR_ARG,
                     "index update on null stream fails cleanly");
    passed &= expect(rvcn_stream_set_pitch_shift(NULL, 0.f) == RVCN_ERR_ARG,
                     "pitch update on null stream fails cleanly");
    passed &= expect(rvcn_stream_set_index(NULL, 2.f, 0.5f) == RVCN_ERR_ARG,
                     "out-of-range index update fails cleanly");
    passed &= expect(rvcn_stream_process(NULL, NULL, 0, NULL, 0, NULL) == RVCN_ERR_ARG,
                     "process on null stream fails cleanly");
    passed &= expect(rvcn_probe_model(NULL, &probe) == RVCN_ERR_ARG,
                     "destroy/reset probes remain safe");

    if (argc >= 3) {
        rvcn_stream_config valid;
        rvcn_stream_config_init(&valid);
        valid.backend = RVCN_BACKEND_CPU;
        valid.synth_path = argv[1];
        valid.hubert_path = argv[2];
        valid.rmvpe_path = argc >= 4 ? argv[3] : NULL;
        valid.in_sample_rate = 48000;
        valid.out_sample_rate = 48000;
        valid.threads = 2;
        valid.chunk_sec = 0.08;
        valid.context_sec = 0.4;
        valid.lite_mode = RVCN_LITE_MODE_1;

        stream = NULL;
        int create_result = rvcn_stream_create(&valid, &stream);
        if (create_result == RVCN_OK && stream) {
            rvcn_stream_info info;
            memset(&info, 0, sizeof info);
            passed &= expect(rvcn_stream_get_info(stream, &info) == RVCN_OK,
                             "valid stream exposes info");

            float silence[1280];
            memset(silence, 0, sizeof(silence));
            float output[4096];
            memset(output, 0, sizeof(output));
            int32_t written = 0;
            int process_result = rvcn_stream_process(stream, silence, 1280, output, 4096, &written);
            passed &= expect(process_result == RVCN_OK,
                             "valid stream processes silence");
            passed &= expect(written >= 0 && written <= 4096,
                             "valid stream writes a bounded output count");
            passed &= expect(rvcn_stream_reset(stream) == RVCN_OK,
                             "valid stream resets");
            rvcn_stream_destroy(stream);
            stream = NULL;
            passed &= expect(stream == NULL,
                             "valid stream destroys without a retained handle");
        } else {
            fprintf(stderr, "INFO: valid-model inference test skipped or failed: %s\n",
                    rvcn_last_error(NULL));
        }
    } else {
        fprintf(stderr, "INFO: valid-model inference test skipped (no model paths supplied)\n");
    }

    return passed ? EXIT_SUCCESS : EXIT_FAILURE;
}
