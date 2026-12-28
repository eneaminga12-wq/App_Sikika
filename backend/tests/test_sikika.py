"""Unit/integration checks. Synthetic features test software only, not sign accuracy."""
import os, tempfile, unittest
from pathlib import Path
from unittest.mock import Mock
from io import BytesIO
from PIL import Image
import numpy as np
from fastapi.testclient import TestClient
from sikika.api import create_app
from sikika.vision import HandDetector, NoSingleHand, InvalidImage,normalize
from sikika.store import Store,DataError

def mock_features(cls,seed):
    rng=np.random.default_rng(seed)
    a=np.zeros(63,dtype=np.float32)
    if cls==0: a[3:20]=.8
    else: a[30:54]=-.8
    a+=rng.normal(0,.025,63).astype(np.float32)
    return a

class ApiTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.root=Path(self.temp.name)
        self.detector=Mock()
        self.detector.ready.return_value=True
        self.detector.extract.return_value=(mock_features(0,1),'Right')
        self.app=create_app(self.root,self.detector,'test-only-token')
        self.client=TestClient(self.app)
        self.h={'X-Sikika-Token':'test-only-token'}
    def tearDown(self):
        self.client.close();self.temp.cleanup()
    def sample(self,label,participant,split,feat,consent='true'):
        self.detector.extract.return_value=(feat,'Right')
        return self.client.post('/api/training/sample',headers=self.h,files={'image':('input.jpg',b'test-only','image/jpeg')},
            data={'label':label,'participant':participant,'split':split,'consent':consent})
    def predict(self,feat):
        self.detector.extract.return_value=(feat,'Right')
        return self.client.post('/api/ai/predict',headers=self.h,files={'image':('test.jpg',b'test-only','image/jpeg')},data={'consent':'true'})
    def test_health_and_auth(self):
        self.assertEqual(self.client.get('/health').status_code,200)
        self.assertEqual(self.client.get('/api/status').status_code,401)
        self.assertEqual(self.client.get('/api/status',headers={'X-Sikika-Token':'tést'.encode('latin-1')}).status_code,401)
        self.assertTrue(self.client.get('/api/status',headers=self.h).json()['detector_ready'])
        self.assertEqual(self.client.get('/').status_code,200)
    def test_untrained_and_consent(self):
        self.assertEqual(self.predict(mock_features(0,1)).json()['reason'],'model_not_trained')
        self.assertEqual(self.sample('TEST A','p01','train',mock_features(0,1),'false').status_code,400)
        self.assertEqual(self.client.post('/api/training/train',headers=self.h).status_code,422)
    def test_full_train_evaluate_predict_and_stale(self):
        for label,cls in [('TEST A',0),('TEST B',1)]:
            for seed in range(5):
                r=self.sample(label,'p01','train',mock_features(cls,seed))
                self.assertEqual(r.status_code,200,r.text)
        self.assertEqual(self.sample('TEST A','p01','test',mock_features(0,9)).status_code,422)
        self.assertEqual(self.sample('TEST A','p01','train',mock_features(0,0)).status_code,422)
        for label,cls in [('TEST A',0),('TEST B',1)]:
            r=self.sample(label,'p02','test',mock_features(cls,11))
            self.assertEqual(r.status_code,200,r.text)
        train=self.client.post('/api/training/train',headers=self.h)
        self.assertEqual(train.status_code,200,train.text);self.assertTrue(train.json()['trained'])
        ev=self.client.post('/api/training/evaluate',headers=self.h)
        self.assertEqual(ev.status_code,200,ev.text);self.assertEqual(ev.json()['total'],2)
        self.assertEqual(ev.json()['correct'],2)
        for cls,label in [(0,'TEST A'),(1,'TEST B')]:
            r=self.predict(mock_features(cls,20))
            self.assertEqual(r.status_code,200);self.assertEqual(r.json()['label'],label)
            self.assertTrue(r.json()['requires_confirmation'])
        uncertain=self.predict(np.ones(63,dtype=np.float32)*.95).json()
        self.assertFalse(uncertain['recognized'])
        exported=self.client.get('/api/training/export',headers=self.h).json()
        self.assertEqual(len(exported['samples']),12)
        self.assertNotIn('image',exported['samples'][0])
        reopened=create_app(self.root,self.detector,'test-only-token')
        with TestClient(reopened) as second:
            self.assertTrue(second.get('/api/status',headers=self.h).json()['trained'])
        self.assertEqual(self.sample('TEST A','p03','train',mock_features(0,30)).status_code,200)
        self.assertEqual(self.predict(mock_features(0,20)).json()['reason'],'model_stale')
    def test_no_hand_and_invalid_image(self):
        self.detector.extract.side_effect=NoSingleHand('One hand only.')
        response=self.client.post('/api/training/sample',headers=self.h,files={'image':('x.jpg',b'fixture','image/jpeg')},data={'label':'A','participant':'p01','split':'train','consent':'true'})
        self.assertEqual(response.status_code,422)

class VisionTests(unittest.TestCase):
    def test_normalization_translation_scale_invariance(self):
        p=np.random.default_rng(5).random((21,3))
        np.testing.assert_allclose(normalize(p,'Right'),normalize(p*2+[10,5,3],'Right'),atol=2e-6)
        with self.assertRaises(NoSingleHand): normalize(np.zeros((21,3)),'Right')
    def test_real_mediapipe_blank_rejection(self):
        model=Path(__file__).resolve().parents[1]/'assets'/'hand_landmarker.task'
        if not model.exists(): self.skipTest('Download the official MediaPipe model to run the real detector test.')
        detector=HandDetector(model)
        try:
            self.assertTrue(detector.ready())
            buf=BytesIO();Image.new('RGB',(240,240),'white').save(buf,'PNG')
            with self.assertRaises(NoSingleHand): detector.extract(buf.getvalue())
            with self.assertRaises(InvalidImage): detector.extract(b'not-an-image')
            sample=os.environ.get('SIKIKA_TEST_HAND_IMAGE')
            if sample:
                x,hand=detector.extract(Path(sample).read_bytes())
                self.assertEqual(x.shape,(63,))
        finally: detector.close()

if __name__=='__main__': unittest.main()
