"""Write original random test weights using the pinned llama.cpp GGUF writer.
Test fixture only. It has no trained language ability.
"""
import sys
import gguf
import numpy as np

writer = gguf.GGUFWriter(sys.argv[1], "llama")
writer.add_name("HomePad test")
writer.add_context_length(512)
writer.add_embedding_length(64)
writer.add_block_count(1)
writer.add_feed_forward_length(128)
writer.add_head_count(4)
writer.add_head_count_kv(4)
writer.add_layer_norm_rms_eps(1e-5)
writer.add_rope_dimension_count(16)
writer.add_tokenizer_model("llama")
tokens = ["<unk>", "<s>", "</s>"] + [f"<0x{i:02X}>" for i in range(256)] + ["▁"] + list("abcdefghijklmnopqrstuvwxyz")
writer.add_token_list(tokens)
writer.add_token_scores([0.0] * len(tokens))
writer.add_token_types([2,3,3] + [6]*256 + [1]*27)
writer.add_bos_token_id(1)
writer.add_eos_token_id(2)
writer.add_unk_token_id(0)
rng = np.random.default_rng(1234)
def matrix(name, rows, columns):
    writer.add_tensor(name, rng.standard_normal((rows,columns)).astype(np.float32)*0.05)
matrix("token_embd.weight",len(tokens),64)
matrix("output.weight",len(tokens),64)
for key in ("output_norm", "blk.0.attn_norm", "blk.0.ffn_norm"):
    writer.add_tensor(key+".weight",np.ones(64,dtype=np.float32))
for key in ("q","k","v","output"):
    matrix("blk.0.attn_"+key+".weight",64,64)
matrix("blk.0.ffn_gate.weight",128,64)
matrix("blk.0.ffn_up.weight",128,64)
matrix("blk.0.ffn_down.weight",64,128)
writer.write_header_to_file()
writer.write_kv_data_to_file()
writer.write_tensors_to_file()
writer.close()
